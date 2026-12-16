"""Workspace-scoped in-app alerts for low stock."""
import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import and_, delete, or_, select
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.db import get_db
from app.models import (Product, StockLevelAlert, StockLevelAlertRead,
                        Workspace, WorkspaceMember)

router = APIRouter(prefix="/api/v1", tags=["notifications"])


def _profile_workspace_ids(profile_id: uuid.UUID, db: Session) -> list[uuid.UUID]:
    return db.scalars(select(Workspace.id).outerjoin(
        WorkspaceMember,
        and_(WorkspaceMember.workspace_id == Workspace.id,
             WorkspaceMember.user_id == profile_id,
             WorkspaceMember.status == "active"),
    ).where(or_(Workspace.owner_user_id == profile_id,
                WorkspaceMember.user_id == profile_id))).all()


def reconcile_stock_alert(db: Session, product: Product) -> None:
    """Keep the in-app alert active until stock rises above its configured threshold."""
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
        if alert is None:
            db.add(StockLevelAlert(workspace_id=product.workspace_id,
                product_id=product.id, title="Stock bas", body=body))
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
    elif alert is not None and alert.active:
        alert.active = False
        alert.resolved_at = now


def _serialize(alert: StockLevelAlert, read_at=None) -> dict:
    return {
        "id": str(alert.id),
        "title": alert.title,
        "body": alert.body,
        "kind": "stock_low",
        "created_at": alert.created_at.isoformat(),
        "archived_at": alert.resolved_at.isoformat() if alert.resolved_at else None,
        "is_read": read_at is not None,
        "read_at": read_at.isoformat() if read_at else None,
    }


@router.get("/notifications")
def list_notifications(profile: CurrentProfile, db: Session = Depends(get_db)):
    workspace_ids = _profile_workspace_ids(profile.id, db)
    if not workspace_ids:
        return {"items": []}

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
        .order_by(StockLevelAlert.created_at.desc())
        .limit(100)
    ).all()
    return {"items": [_serialize(alert, read_at) for alert, read_at in rows]}


@router.post("/notifications/{notification_id}/read")
def mark_notification_read(notification_id: uuid.UUID, profile: CurrentProfile,
                           db: Session = Depends(get_db)):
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
