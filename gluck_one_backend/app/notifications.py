"""In-app notifications and Firebase Cloud Messaging dispatch."""
import json
import logging
import threading
import uuid
from datetime import datetime, timedelta, timezone
from hmac import compare_digest

from fastapi import APIRouter, Depends, Header, HTTPException, Query
from sqlalchemy import and_, delete, or_, select
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.config import settings
from app.db import get_db
from app.admin_announcements import InAppAnnouncement, InAppAnnouncementRead
from app.models import (AppNotification, CustomerOrder, Product, PushDevice,
                        StockLevelAlert, StockLevelAlertRead, SupplierOrder,
                        Workspace, WorkspaceMember)
from app.schemas import PushDeviceRegister

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1", tags=["notifications"])
_firebase_app = None
_firebase_lock = threading.Lock()


def _profile_workspace_ids(profile_id: uuid.UUID, db: Session) -> list[uuid.UUID]:
    return db.scalars(select(Workspace.id).outerjoin(
        WorkspaceMember,
        and_(WorkspaceMember.workspace_id == Workspace.id,
             WorkspaceMember.user_id == profile_id,
             WorkspaceMember.status == "active"),
    ).where(or_(Workspace.owner_user_id == profile_id,
                WorkspaceMember.user_id == profile_id))).all()


def _workspace_user_ids(workspace_id: uuid.UUID, db: Session) -> set[uuid.UUID]:
    workspace = db.get(Workspace, workspace_id)
    if workspace is None:
        return set()
    ids = set(db.scalars(select(WorkspaceMember.user_id).where(
        WorkspaceMember.workspace_id == workspace_id,
        WorkspaceMember.status == "active")).all())
    ids.add(workspace.owner_user_id)
    return ids


def queue_workspace_notification(db: Session, workspace_id: uuid.UUID, *, kind: str,
                                 title: str, body: str, dedupe_key: str,
                                 data: dict | None = None) -> int:
    """Persist one inbox/outbox item per active workspace user, idempotently."""
    created = 0
    for user_id in _workspace_user_ids(workspace_id, db):
        existing = db.scalar(select(AppNotification.id).where(
            AppNotification.workspace_id == workspace_id,
            AppNotification.user_id == user_id,
            AppNotification.dedupe_key == dedupe_key))
        if existing is None:
            db.add(AppNotification(workspace_id=workspace_id, user_id=user_id,
                dedupe_key=dedupe_key, kind=kind, title=title, body=body,
                data=data or {}))
            created += 1
    return created


def reconcile_stock_alert(db: Session, product: Product) -> None:
    """Keep the low-stock inbox alert active and queue one push per alert cycle."""
    if product.workspace_id is None:
        return
    should_alert = (not product.archived and product.alert_threshold > 0
                    and product.stock_quantity <= product.alert_threshold)
    alert = db.scalar(select(StockLevelAlert).where(
        StockLevelAlert.workspace_id == product.workspace_id,
        StockLevelAlert.product_id == product.id,
    ).with_for_update())
    now = datetime.now(timezone.utc)
    if should_alert:
        body = (f"Le stock de « {product.name} » est de {product.stock_quantity} "
                f"{product.unit}. Seuil d’alerte : {product.alert_threshold} {product.unit}.")
        new_cycle = alert is None or not alert.active
        if alert is None:
            alert = StockLevelAlert(workspace_id=product.workspace_id,
                product_id=product.id, title="Stock bas", body=body)
            db.add(alert)
            db.flush()
        elif not alert.active:
            alert.active = True
            alert.created_at = now
            alert.resolved_at = None
            alert.title = "Stock bas"
            alert.body = body
            db.execute(delete(StockLevelAlertRead).where(
                StockLevelAlertRead.alert_id == alert.id))
        elif alert.body != body:
            alert.body = body
        if new_cycle:
            queue_workspace_notification(db, product.workspace_id,
                kind="stock_low", title="Stock bas", body=body,
                dedupe_key=f"stock-low:{alert.id}:{now.isoformat()}",
                data={"product_id": str(product.id)})
    elif alert is not None and alert.active:
        alert.active = False
        alert.resolved_at = now


def _serialize_stock(alert: StockLevelAlert, read_at=None) -> dict:
    return {
        "id": str(alert.id), "title": alert.title, "body": alert.body,
        "kind": "stock_low", "created_at": alert.created_at.isoformat(),
        "archived_at": alert.resolved_at.isoformat() if alert.resolved_at else None,
        "is_read": read_at is not None,
        "read_at": read_at.isoformat() if read_at else None,
    }


def _serialize_event(event: AppNotification) -> dict:
    return {"id": str(event.id), "title": event.title, "body": event.body,
        "kind": event.kind, "created_at": event.created_at.isoformat(),
        "archived_at": None, "is_read": event.read_at is not None,
        "read_at": event.read_at.isoformat() if event.read_at else None,
        "data": event.data or {}}


def _firebase_messaging():
    global _firebase_app
    configured = settings().firebase_service_account_json
    if configured is None or not configured.get_secret_value().strip():
        return None
    with _firebase_lock:
        if _firebase_app is None:
            try:
                import firebase_admin
                from firebase_admin import credentials
                service_account = json.loads(configured.get_secret_value())
                _firebase_app = firebase_admin.initialize_app(
                    credentials.Certificate(service_account))
            except Exception as exc:
                logger.error("Firebase push initialization failed (%s).", type(exc).__name__)
                return None
    from firebase_admin import messaging
    return messaging


def _send_pending_push(db: Session, limit: int = 300) -> dict[str, int]:
    messaging = _firebase_messaging()
    if messaging is None:
        return {"sent": 0, "failed": 0, "not_configured": 1}
    now = datetime.now(timezone.utc)
    rows = db.scalars(select(AppNotification).where(
        AppNotification.push_sent_at.is_(None),
        AppNotification.created_at >= now - timedelta(days=3),
    ).order_by(AppNotification.created_at).limit(limit).with_for_update(skip_locked=True)).all()
    sent = failed = 0
    for event in rows:
        devices = db.scalars(select(PushDevice).where(
            PushDevice.user_id == event.user_id, PushDevice.active.is_(True))).all()
        if not devices:
            continue
        messages = [messaging.Message(
            token=device.token,
            notification=messaging.Notification(title=event.title, body=event.body),
            data={str(k): str(v) for k, v in (event.data or {}).items()},
            android=messaging.AndroidConfig(priority="high"),
            apns=messaging.APNSConfig(headers={"apns-priority": "10"}),
        ) for device in devices]
        try:
            result = messaging.send_each(messages)
        except Exception as exc:
            event.push_attempts += 1
            event.push_error = f"Erreur d’envoi ({type(exc).__name__})."
            failed += 1
            continue
        event.push_attempts += 1
        if result.success_count:
            event.push_sent_at = now
            event.push_error = None
            sent += 1
        else:
            event.push_error = "Aucun appareil n’a accepté cette notification."
            failed += 1
        for device, response in zip(devices, result.responses):
            if not response.success:
                code = getattr(getattr(response, "exception", None), "code", None)
                if str(code).lower() in {"unregistered", "registration-token-not-registered"}:
                    device.active = False
    db.commit()
    return {"sent": sent, "failed": failed, "not_configured": 0}


def _queue_due_order_reminders(db: Session, now: datetime) -> int:
    horizon = now + timedelta(hours=24)
    supplier_orders = db.scalars(select(SupplierOrder).where(
        SupplierOrder.status == "pending",
        SupplierOrder.expected_delivery_at.is_not(None),
        SupplierOrder.expected_delivery_at <= horizon)).all()
    customer_orders = db.scalars(select(CustomerOrder).where(
        CustomerOrder.status == "pending",
        CustomerOrder.expected_delivery_at.is_not(None),
        CustomerOrder.expected_delivery_at <= horizon)).all()
    added = 0
    for kind, orders in (("supplier", supplier_orders), ("customer", customer_orders)):
        for order in orders:
            due = order.expected_delivery_at
            if due.tzinfo is None:
                due = due.replace(tzinfo=timezone.utc)
            phase = "due" if due <= now else "24h"
            name = order.supplier_name if kind == "supplier" else order.customer_name
            body = (f"La livraison de la commande auprès de {name} est prévue maintenant."
                    if phase == "due" else
                    f"La livraison de la commande auprès de {name} est prévue dans les prochaines 24 heures.")
            added += queue_workspace_notification(db, order.workspace_id,
                kind=f"{kind}_delivery_{phase}", title="Livraison à suivre", body=body,
                dedupe_key=f"{kind}-delivery:{order.id}:{due.isoformat()}:{phase}",
                data={"order_type": kind, "order_id": str(order.id)})
    return added


@router.post("/notifications/devices", status_code=204)
def register_push_device(payload: PushDeviceRegister, profile: CurrentProfile,
                         db: Session = Depends(get_db)):
    device = db.scalar(select(PushDevice).where(PushDevice.token == payload.token).with_for_update())
    now = datetime.now(timezone.utc)
    if device is None:
        db.add(PushDevice(user_id=profile.id, token=payload.token,
            platform=payload.platform, active=True))
    else:
        device.user_id = profile.id
        device.platform = payload.platform
        device.active = True
        device.updated_at = now
    db.commit()


@router.post("/notifications/devices/deactivate", status_code=204)
def deactivate_push_device(payload: PushDeviceRegister, profile: CurrentProfile,
                           db: Session = Depends(get_db)):
    device = db.scalar(select(PushDevice).where(
        PushDevice.token == payload.token, PushDevice.user_id == profile.id))
    if device is not None:
        device.active = False
        db.commit()


@router.post("/internal/notifications/dispatch")
def dispatch_notifications(authorization: str | None = Header(default=None),
                           db: Session = Depends(get_db)):
    secret = settings().notification_dispatch_secret
    expected = secret.get_secret_value() if secret else ""
    supplied = authorization.removeprefix("Bearer ") if authorization else ""
    if not expected or not compare_digest(supplied, expected):
        raise HTTPException(401, "Authentification interne invalide.")
    queued = _queue_due_order_reminders(db, datetime.now(timezone.utc))
    db.commit()
    result = _send_pending_push(db)
    return {"queued": queued, **result}


@router.get("/notifications")
def list_notifications(profile: CurrentProfile, db: Session = Depends(get_db)):
    workspace_ids = _profile_workspace_ids(profile.id, db)
    if workspace_ids:
        existing_alert_products = select(StockLevelAlert.product_id).where(
            StockLevelAlert.workspace_id.in_(workspace_ids),
            StockLevelAlert.active.is_(True))
        products = db.scalars(select(Product).where(
            Product.workspace_id.in_(workspace_ids), Product.archived.is_(False),
            or_(
                and_(Product.alert_threshold > 0,
                     Product.stock_quantity <= Product.alert_threshold),
                Product.id.in_(existing_alert_products),
            ),
        ).with_for_update()).all()
        for product in products:
            reconcile_stock_alert(db, product)
        db.commit()

        rows = db.execute(
            select(StockLevelAlert, StockLevelAlertRead.read_at)
            .outerjoin(StockLevelAlertRead,
                (StockLevelAlertRead.alert_id == StockLevelAlert.id)
                & (StockLevelAlertRead.user_id == profile.id))
            .where(StockLevelAlert.workspace_id.in_(workspace_ids),
                   StockLevelAlert.active.is_(True))
            .order_by(StockLevelAlert.created_at.desc()).limit(100)
        ).all()
        events = db.scalars(select(AppNotification).where(
            AppNotification.user_id == profile.id,
            AppNotification.workspace_id.in_(workspace_ids),
        ).order_by(AppNotification.created_at.desc()).limit(100)).all()
    else:
        rows = []
        events = []

    announcements = db.execute(
        select(InAppAnnouncement, InAppAnnouncementRead.read_at)
        .outerjoin(InAppAnnouncementRead,
            (InAppAnnouncementRead.announcement_id == InAppAnnouncement.id)
            & (InAppAnnouncementRead.user_id == profile.id))
        .where(InAppAnnouncement.archived_at.is_(None))
        .order_by(InAppAnnouncement.created_at.desc()).limit(100)
    ).all()
    items = [_serialize_stock(alert, read_at) for alert, read_at in rows]
    items.extend(_serialize_event(event) for event in events)
    items.extend({
        "id": str(announcement.id),
        "title": announcement.title,
        "body": announcement.body,
        "kind": announcement.kind,
        "created_at": announcement.created_at.isoformat(),
        "archived_at": None,
        "is_read": read_at is not None,
        "read_at": read_at.isoformat() if read_at else None,
    } for announcement, read_at in announcements)
    items.sort(key=lambda row: row["created_at"], reverse=True)
    return {"items": items[:100]}


@router.post("/notifications/{notification_id}/read")
def mark_notification_read(notification_id: uuid.UUID, profile: CurrentProfile,
                           db: Session = Depends(get_db)):
    event = db.scalar(select(AppNotification).where(
        AppNotification.id == notification_id,
        AppNotification.user_id == profile.id))
    if event is not None:
        if event.read_at is None:
            event.read_at = datetime.now(timezone.utc)
            db.commit()
        return {"id": str(notification_id), "is_read": True,
                "read_at": event.read_at.isoformat()}

    announcement = db.scalar(select(InAppAnnouncement).where(
        InAppAnnouncement.id == notification_id,
        InAppAnnouncement.archived_at.is_(None)))
    if announcement is not None:
        key = (profile.id, notification_id)
        receipt = db.get(InAppAnnouncementRead, key)
        if receipt is None:
            receipt = InAppAnnouncementRead(user_id=profile.id,
                                             announcement_id=notification_id)
            db.add(receipt)
            db.commit()
            db.refresh(receipt)
        return {"id": str(notification_id), "is_read": True,
                "read_at": receipt.read_at.isoformat()}

    workspace_ids = _profile_workspace_ids(profile.id, db)
    alert = db.scalar(select(StockLevelAlert).where(
        StockLevelAlert.id == notification_id,
        StockLevelAlert.active.is_(True),
        StockLevelAlert.workspace_id.in_(workspace_ids or [uuid.UUID(int=0)]),
    ))
    if alert is None:
        raise HTTPException(404, "Cette notification n’est plus disponible.")
    key = (profile.id, notification_id)
    receipt = db.get(StockLevelAlertRead, key)
    if receipt is None:
        receipt = StockLevelAlertRead(user_id=profile.id, alert_id=notification_id)
        db.add(receipt)
        db.commit()
        db.refresh(receipt)
    return {"id": str(notification_id), "is_read": True,
            "read_at": receipt.read_at.isoformat()}
