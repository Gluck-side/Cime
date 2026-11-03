import uuid
from datetime import datetime, timedelta, timezone
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.db import get_db
from app.models import (Expense, Product, Purchase, Sale, StockMovement, Subscription,
                        SubscriptionStatus, SyncConflict)
from app.plans import grandfathered_sync, state_for_user
from app.routers import (adjust_stock, create_expense, create_product,
                         create_purchase, create_sale)
from app.schemas import (ExpenseCreate, ProductCreate, PurchaseCreate, SaleCreate,
                         StockAdjustment, SyncPushRequest)

router = APIRouter(prefix="/api/v1/sync", tags=["synchronisation hors ligne"])


def _is_grandfathered(user_id: uuid.UUID, created_at: datetime, db: Session) -> bool:
    subscription = db.scalar(select(Subscription).where(Subscription.user_id == user_id)
        .order_by(Subscription.created_at.desc()).limit(1))
    if not subscription or subscription.status != SubscriptionStatus.active:
        return False
    start = subscription.started_at
    expiry = subscription.expires_at
    if start.tzinfo is None:
        start = start.replace(tzinfo=timezone.utc)
    if expiry.tzinfo is None:
        expiry = expiry.replace(tzinfo=timezone.utc)
    return start <= created_at <= expiry


def _existing(event_type: str, operation_id: uuid.UUID, user_id: uuid.UUID, db: Session):
    model = {"sale.create": Sale, "purchase.create": Purchase, "expense.create": Expense}.get(event_type)
    if model:
        return db.scalar(select(model).where(model.user_id == user_id,
            model.operation_id == operation_id))
    if event_type == "product.create":
        return db.scalar(select(Product).where(Product.id == operation_id, Product.user_id == user_id))
    if event_type == "stock.adjust":
        return db.scalar(select(StockMovement).where(StockMovement.user_id == user_id,
            StockMovement.operation_id == operation_id))
    return None


@router.post("/push")
def push_operations(batch: SyncPushRequest, profile: CurrentProfile, db: Session = Depends(get_db)):
    results = []
    now = datetime.now(timezone.utc)
    for event in batch.operations:
        event_time = event.created_at
        if event_time.tzinfo is None:
            event_time = event_time.replace(tzinfo=timezone.utc)
        if event_time > now + timedelta(minutes=5):
            results.append({"operation_id": str(event.operation_id), "status": "rejected",
                "acknowledged": False, "code": "future_timestamp", "message": "La date de l’opération est dans le futur."})
            continue
        existing = _existing(event.type, event.operation_id, profile.id, db)
        if existing:
            results.append({"operation_id": str(event.operation_id), "status": "duplicate",
                "acknowledged": True, "server_id": str(existing.id)})
            continue
        payload = dict(event.payload)
        if "operation_id" in payload and payload["operation_id"] != str(event.operation_id):
            results.append({"operation_id": str(event.operation_id), "status": "rejected",
                "acknowledged": False, "code": "id_mismatch", "message": "L’identifiant de l’opération ne correspond pas au lot."})
            continue
        payload["operation_id"] = str(event.operation_id)
        payload["occurred_at"] = event_time.isoformat()
        grandfathered = _is_grandfathered(profile.id, event_time, db)
        try:
            if grandfathered:
                with grandfathered_sync():
                    result = _apply(event.type, payload, profile, db)
            else:
                result = _apply(event.type, payload, profile, db)
            server_id = str(getattr(result, "id", "")) if getattr(result, "id", None) else None
            results.append({"operation_id": str(event.operation_id), "status": "accepted",
                "acknowledged": True, "server_id": server_id, "grandfathered": grandfathered})
        except HTTPException as exc:
            db.rollback()
            if exc.status_code == 409:
                db.add(SyncConflict(user_id=profile.id, operation_id=event.operation_id,
                    entity_type=event.type, reason=str(exc.detail)[:500], client_updated_at=event_time))
                db.commit()
                status = "conflict"
            else:
                status = "rejected"
            detail = exc.detail
            message = detail.get("message", str(detail)) if isinstance(detail, dict) else str(detail)
            code = detail.get("code", "operation_rejected") if isinstance(detail, dict) else "operation_rejected"
            results.append({"operation_id": str(event.operation_id), "status": status,
                "acknowledged": False, "code": code, "message": message})
        except Exception:
            db.rollback()
            results.append({"operation_id": str(event.operation_id), "status": "rejected",
                "acknowledged": False, "code": "sync_failed", "message": "Opération non appliquée; elle reste dans la file locale."})
    state = state_for_user(profile.id, db)
    return {"results": results, "subscription_status": state.status,
            "server_time": now.isoformat(), "unacknowledged": sum(not item["acknowledged"] for item in results)}


def _apply(event_type: str, payload: dict[str, Any], profile, db: Session):
    if event_type == "product.create":
        payload.setdefault("id", payload["operation_id"])
        if str(payload["id"]) != str(payload["operation_id"]):
            raise HTTPException(422, "Pour synchroniser un produit, son UUID doit être l’identifiant de l’opération.")
        return create_product(ProductCreate.model_validate(payload), profile, db)
    if event_type == "sale.create":
        return create_sale(SaleCreate.model_validate(payload), profile, db)
    if event_type == "purchase.create":
        return create_purchase(PurchaseCreate.model_validate(payload), profile, db)
    if event_type == "expense.create":
        return create_expense(ExpenseCreate.model_validate(payload), profile, db)
    if event_type == "stock.adjust":
        product_id = uuid.UUID(payload.pop("product_id"))
        return adjust_stock(product_id, StockAdjustment.model_validate(payload), profile, db)
    raise HTTPException(422, "Type d’opération non pris en charge.")


@router.get("/pull")
def pull_changes(profile: CurrentProfile, db: Session = Depends(get_db),
                 since: datetime | None = None, limit: int = Query(default=300, ge=1, le=500)):
    now = datetime.now(timezone.utc)
    state = state_for_user(profile.id, db)
    history_floor = now - timedelta(days=state.plan.history_days)
    if since is not None and since.tzinfo is None:
        since = since.replace(tzinfo=timezone.utc)
    effective_since = max(since, history_floor) if since is not None else history_floor
    stmt_products = select(Product).where(Product.user_id == profile.id)
    stmt_sales = select(Sale).where(Sale.user_id == profile.id)
    stmt_purchases = select(Purchase).where(Purchase.user_id == profile.id)
    stmt_expenses = select(Expense).where(Expense.user_id == profile.id)
    stmt_conflicts = select(SyncConflict).where(SyncConflict.user_id == profile.id,
        SyncConflict.status == "needs_review")
    if since:
        stmt_products = stmt_products.where(Product.updated_at > since)
    stmt_sales = stmt_sales.where(Sale.occurred_at >= effective_since)
    stmt_purchases = stmt_purchases.where(Purchase.occurred_at >= effective_since)
    stmt_expenses = stmt_expenses.where(Expense.occurred_at >= effective_since)
    products = db.scalars(stmt_products.order_by(Product.updated_at).limit(limit)).all()
    sales = db.scalars(stmt_sales.order_by(Sale.occurred_at).limit(limit)).all()
    purchases = db.scalars(stmt_purchases.order_by(Purchase.occurred_at).limit(limit)).all()
    expenses = db.scalars(stmt_expenses.order_by(Expense.occurred_at).limit(limit)).all()
    conflicts = db.scalars(stmt_conflicts.order_by(SyncConflict.created_at.desc()).limit(100)).all()
    return {"server_time": now.isoformat(), "history_visible_since": history_floor.isoformat(),
        "products": [{"id": str(p.id), "name": p.name, "unit": p.unit, "retail_price": p.retail_price,
            "purchase_price": p.purchase_price, "stock_quantity": str(p.stock_quantity),
            "updated_at": p.updated_at.isoformat()} for p in products],
        "sales": [{"id": str(s.id), "operation_id": str(s.operation_id), "total_amount": s.total_amount,
            "amount_paid": s.amount_paid, "occurred_at": s.occurred_at.isoformat()} for s in sales],
        "purchases": [{"id": str(p.id), "operation_id": str(p.operation_id), "total_amount": p.total_amount,
            "amount_paid": p.amount_paid, "occurred_at": p.occurred_at.isoformat()} for p in purchases],
        "expenses": [{"id": str(e.id), "operation_id": str(e.operation_id), "label": e.label,
            "amount": e.amount, "occurred_at": e.occurred_at.isoformat()} for e in expenses],
        "conflicts": [{"operation_id": str(c.operation_id), "entity_type": c.entity_type,
            "reason": c.reason, "status": c.status} for c in conflicts]}
