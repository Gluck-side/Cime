import uuid
from datetime import datetime, timedelta, timezone
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import and_, false, func, or_, select
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.db import get_db
from app.models import (CustomerOrder, CustomerOrderPayment, Expense, Product, Purchase,
                        Sale, StockMovement, SupplierOrder, Subscription,
                        SubscriptionStatus, SyncConflict, Workspace)
from app.plans import grandfathered_sync, state_for_workspace
from app.routers import (add_customer_order_payment, adjust_stock,
                         create_customer_order, create_expense, create_product,
                         create_purchase, create_sale, create_supplier_order,
                         deliver_customer_order, receive_supplier_order,
                         update_customer_order, update_expense, update_product,
                         update_supplier_order)
from app.schemas import (ExpenseCreate, ExpenseUpdate, ProductCreate, ProductUpdate, PurchaseCreate, SaleCreate,
                         CustomerOrderCreate, CustomerOrderPaymentCreate, CustomerOrderUpdate,
                         StockAdjustment, SupplierOrderCreate, SupplierOrderUpdate,
                         SyncPushRequest)
from app.workspace_routes import (ActiveWorkspace, require_workspace_permission)

router = APIRouter(prefix="/api/v1/sync", tags=["synchronisation hors ligne"])


def _is_grandfathered(workspace_id: uuid.UUID, created_at: datetime, db: Session) -> bool:
    subscription = db.scalar(select(Subscription).where(Subscription.workspace_id == workspace_id)
        .order_by(Subscription.created_at.desc()).limit(1))
    if subscription is None:
        workspace = db.get(Workspace, workspace_id)
        if workspace is not None and workspace.workspace_type == "personal":
            subscription = db.scalar(select(Subscription).where(
                Subscription.workspace_id.is_(None), Subscription.user_id == workspace.owner_user_id)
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


def _existing(event_type: str, operation_id: uuid.UUID, workspace_id: uuid.UUID, db: Session):
    model = {"sale.create": Sale, "purchase.create": Purchase, "expense.create": Expense,
             "supplier_order.create": SupplierOrder,
             "customer_order.create": CustomerOrder,
             "customer_order.payment": CustomerOrderPayment}.get(event_type)
    if model:
        return db.scalar(select(model).where(model.workspace_id == workspace_id,
            model.operation_id == operation_id))
    if event_type == "product.create":
        return db.scalar(select(Product).where(Product.id == operation_id, Product.workspace_id == workspace_id))
    if event_type == "stock.adjust":
        return db.scalar(select(StockMovement).where(StockMovement.workspace_id == workspace_id,
            StockMovement.operation_id == operation_id))
    return None


@router.post("/push")
def push_operations(batch: SyncPushRequest, profile: CurrentProfile, workspace: ActiveWorkspace,
                    db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "workspace.read")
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
        # A payment has its own idempotency ID in the payload, distinct from
        # the outbox event ID used to correlate the push result. Preserve and
        # check that payment ID so retries cannot create a duplicate payment.
        effective_operation_id = event.operation_id
        if event.type == "customer_order.payment":
            try:
                effective_operation_id = uuid.UUID(str(event.payload["operation_id"]))
            except (KeyError, TypeError, ValueError):
                results.append({"operation_id": str(event.operation_id), "status": "rejected",
                    "acknowledged": False, "code": "invalid_payment_id",
                    "message": "L’identifiant du paiement est invalide."})
                continue
        existing = _existing(event.type, effective_operation_id, workspace.id, db)
        if existing:
            results.append({"operation_id": str(event.operation_id), "status": "duplicate",
                "acknowledged": True, "server_id": str(existing.id)})
            continue
        payload = dict(event.payload)
        if (event.type != "customer_order.payment" and "operation_id" in payload
                and payload["operation_id"] != str(event.operation_id)):
            results.append({"operation_id": str(event.operation_id), "status": "rejected",
                "acknowledged": False, "code": "id_mismatch", "message": "L’identifiant de l’opération ne correspond pas au lot."})
            continue
        if event.type != "customer_order.payment":
            payload["operation_id"] = str(event.operation_id)
        payload["occurred_at"] = event_time.isoformat()
        grandfathered = _is_grandfathered(workspace.id, event_time, db)
        try:
            if grandfathered:
                with grandfathered_sync():
                    result = _apply(event.type, payload, profile, workspace, db)
            else:
                result = _apply(event.type, payload, profile, workspace, db)
            server_id = str(getattr(result, "id", "")) if getattr(result, "id", None) else None
            results.append({"operation_id": str(event.operation_id), "status": "accepted",
                "acknowledged": True, "server_id": server_id, "grandfathered": grandfathered})
        except HTTPException as exc:
            db.rollback()
            if exc.status_code == 409:
                db.add(SyncConflict(user_id=profile.id, workspace_id=workspace.id,
                    created_by=profile.id, operation_id=event.operation_id,
                    entity_type=event.type, reason=str(exc.detail)[:500], client_updated_at=event_time))
                db.commit()
                status = "conflict"
            else:
                status = "rejected"
            detail = exc.detail
            message = detail.get("message", str(detail)) if isinstance(detail, dict) else str(detail)
            code = detail.get("code", "operation_rejected") if isinstance(detail, dict) else "operation_rejected"
            results.append({"operation_id": str(event.operation_id), "status": status,
                # A conflict is durably recorded above. Acknowledge it to the
                # client so it leaves the retry queue; the conflict remains
                # available through the pull endpoint for review/resolution.
                "acknowledged": status == "conflict", "code": code, "message": message})
        except Exception:
            db.rollback()
            results.append({"operation_id": str(event.operation_id), "status": "rejected",
                "acknowledged": False, "code": "sync_failed", "message": "Opération non appliquée; elle reste dans la file locale."})
    state = state_for_workspace(workspace.id, db)
    return {"results": results, "subscription_status": state.status,
            "server_time": now.isoformat(), "unacknowledged": sum(not item["acknowledged"] for item in results)}


def _apply(event_type: str, payload: dict[str, Any], profile, workspace, db: Session):
    if event_type == "product.create":
        payload.setdefault("id", payload["operation_id"])
        if str(payload["id"]) != str(payload["operation_id"]):
            raise HTTPException(422, "Pour synchroniser un produit, son UUID doit être l’identifiant de l’opération.")
        return create_product(ProductCreate.model_validate(payload), profile, workspace, db)
    if event_type == "product.update":
        product_id = uuid.UUID(payload.pop("product_id"))
        return update_product(product_id, ProductUpdate.model_validate(payload), profile, workspace, db)
    if event_type == "sale.create":
        return create_sale(SaleCreate.model_validate(payload), profile, workspace, db)
    if event_type == "purchase.create":
        return create_purchase(PurchaseCreate.model_validate(payload), profile, workspace, db)
    if event_type == "expense.create":
        return create_expense(ExpenseCreate.model_validate(payload), profile, workspace, db)
    if event_type == "expense.update":
        expense_id = uuid.UUID(payload.pop("expense_id"))
        return update_expense(expense_id, ExpenseUpdate.model_validate(payload),
                              profile, workspace, db)
    if event_type == "stock.adjust":
        product_id = uuid.UUID(payload.pop("product_id"))
        return adjust_stock(product_id, StockAdjustment.model_validate(payload), profile, workspace, db)
    if event_type == "supplier_order.create":
        return create_supplier_order(SupplierOrderCreate.model_validate(payload), profile, workspace, db)
    if event_type == "supplier_order.update":
        order_id = uuid.UUID(payload.pop("order_id"))
        return update_supplier_order(order_id, SupplierOrderUpdate.model_validate(payload),
                                     profile, workspace, db)
    if event_type == "supplier_order.receive":
        order_id = uuid.UUID(payload["order_id"])
        return receive_supplier_order(order_id, profile, workspace, db)
    if event_type == "customer_order.create":
        return create_customer_order(CustomerOrderCreate.model_validate(payload), profile, workspace, db)
    if event_type == "customer_order.update":
        order_id = uuid.UUID(payload.pop("order_id"))
        return update_customer_order(order_id, CustomerOrderUpdate.model_validate(payload),
                                     profile, workspace, db)
    if event_type == "customer_order.payment":
        order_id = uuid.UUID(payload.pop("order_id"))
        return add_customer_order_payment(order_id,
            CustomerOrderPaymentCreate.model_validate(payload), profile, workspace, db)
    if event_type == "customer_order.deliver":
        order_id = uuid.UUID(payload.pop("order_id"))
        return deliver_customer_order(order_id, profile, workspace, db,
            delivery_payment=int(payload.get("delivery_payment", 0)),
            payment_method=str(payload.get("payment_method", "cash")))
    raise HTTPException(422, "Type d’opération non pris en charge.")


@router.get("/pull")
def pull_changes(profile: CurrentProfile, workspace: ActiveWorkspace, db: Session = Depends(get_db),
                 since: datetime | None = None, snapshot: datetime | None = None,
                 limit: int = Query(default=300, ge=1, le=500),
                 products_after_updated_at: datetime | None = None,
                 products_after_id: uuid.UUID | None = None,
                 sales_after_created_at: datetime | None = None,
                 sales_after_id: uuid.UUID | None = None,
                 purchases_after_created_at: datetime | None = None,
                 purchases_after_id: uuid.UUID | None = None,
                 expenses_after_created_at: datetime | None = None,
                 expenses_after_id: uuid.UUID | None = None,
                 conflicts_after_created_at: datetime | None = None,
                 conflicts_after_id: uuid.UUID | None = None):
    now = datetime.now(timezone.utc)
    snapshot_time = snapshot or now
    if snapshot_time.tzinfo is None:
        snapshot_time = snapshot_time.replace(tzinfo=timezone.utc)
    if snapshot_time > now + timedelta(minutes=5):
        raise HTTPException(422, "L’instantané de synchronisation est invalide.")
    require_workspace_permission(workspace, "workspace.read")
    state = state_for_workspace(workspace.id, db)
    history_floor = snapshot_time - timedelta(days=state.plan.history_days)
    if since is not None and since.tzinfo is None:
        since = since.replace(tzinfo=timezone.utc)

    # All rows are scoped to the authorized workspace and bounded by one snapshot.
    can_read_costs = workspace.allows("products.read")
    can_read_sales_catalog = can_read_costs or workspace.allows("sales.catalog.read")
    stmt_products = select(Product).where(Product.workspace_id == workspace.id,
        Product.updated_at <= snapshot_time) if can_read_sales_catalog else select(Product).where(false())
    stmt_sales = select(Sale).where(Sale.workspace_id == workspace.id,
        Sale.occurred_at >= history_floor, Sale.created_at <= snapshot_time) if workspace.allows("sales.read") else select(Sale).where(false())
    stmt_purchases = select(Purchase).where(Purchase.workspace_id == workspace.id,
        Purchase.occurred_at >= history_floor, Purchase.created_at <= snapshot_time) if workspace.allows("purchases.read") else select(Purchase).where(false())
    stmt_expenses = select(Expense).where(Expense.workspace_id == workspace.id,
        Expense.occurred_at >= history_floor, Expense.created_at <= snapshot_time) if workspace.allows("expenses.read") else select(Expense).where(false())
    stmt_conflicts = select(SyncConflict).where(SyncConflict.workspace_id == workspace.id,
        SyncConflict.status == "needs_review", SyncConflict.created_at <= snapshot_time)
    if since is not None:
        # The one-second overlap handles SQLite precision and is safe with client upserts.
        product_cursor = since - timedelta(seconds=1)
        server_cursor = max(product_cursor, history_floor)
        stmt_products = stmt_products.where(Product.updated_at >= product_cursor)
        stmt_sales = stmt_sales.where(Sale.created_at >= server_cursor)
        stmt_purchases = stmt_purchases.where(Purchase.created_at >= server_cursor)
        stmt_expenses = stmt_expenses.where(Expense.created_at >= server_cursor)

    def apply_keyset(statement, timestamp_column, id_column, timestamp, row_id):
        if (timestamp is None) != (row_id is None):
            raise HTTPException(422, "Le curseur de synchronisation est incomplet.")
        if timestamp is None:
            return statement
        if timestamp.tzinfo is None:
            timestamp = timestamp.replace(tzinfo=timezone.utc)
        if db.get_bind().dialect.name == "sqlite":
            # SQLite CURRENT_TIMESTAMP has second precision; normalize both sides so
            # a cursor at the same instant is not compared to a padded .000000 value.
            column = func.strftime("%Y-%m-%d %H:%M:%S", timestamp_column)
            value = timestamp.strftime("%Y-%m-%d %H:%M:%S")
            return statement.where(or_(column > value,
                and_(column == value, id_column > row_id)))
        return statement.where(or_(timestamp_column > timestamp,
            and_(timestamp_column == timestamp, id_column > row_id)))

    stmt_products = apply_keyset(stmt_products, Product.updated_at, Product.id,
        products_after_updated_at, products_after_id)
    stmt_sales = apply_keyset(stmt_sales, Sale.created_at, Sale.id,
        sales_after_created_at, sales_after_id)
    stmt_purchases = apply_keyset(stmt_purchases, Purchase.created_at, Purchase.id,
        purchases_after_created_at, purchases_after_id)
    stmt_expenses = apply_keyset(stmt_expenses, Expense.created_at, Expense.id,
        expenses_after_created_at, expenses_after_id)
    stmt_conflicts = apply_keyset(stmt_conflicts, SyncConflict.created_at, SyncConflict.id,
        conflicts_after_created_at, conflicts_after_id)

    def read_page(statement, timestamp_column, id_column, page_limit):
        rows = db.scalars(statement.order_by(timestamp_column, id_column).limit(page_limit + 1)).all()
        page = rows[:page_limit]
        has_more = len(rows) > page_limit
        cursor = {"timestamp": getattr(page[-1], timestamp_column.key).isoformat(),
                  "id": str(getattr(page[-1], id_column.key))} if page else None
        return page, has_more, cursor

    products, more_products, next_products = read_page(stmt_products, Product.updated_at, Product.id, limit)
    sales, more_sales, next_sales = read_page(stmt_sales, Sale.created_at, Sale.id, limit)
    purchases, more_purchases, next_purchases = read_page(stmt_purchases, Purchase.created_at, Purchase.id, limit)
    expenses, more_expenses, next_expenses = read_page(stmt_expenses, Expense.created_at, Expense.id, limit)
    conflicts, more_conflicts, next_conflicts = read_page(stmt_conflicts, SyncConflict.created_at, SyncConflict.id, 100)
    has_more = {"products": more_products, "sales": more_sales,
        "purchases": more_purchases, "expenses": more_expenses, "conflicts": more_conflicts}
    next_cursors = {"products": next_products, "sales": next_sales, "purchases": next_purchases,
        "expenses": next_expenses, "conflicts": next_conflicts}

    return {"server_time": snapshot_time.isoformat(), "history_visible_since": history_floor.isoformat(),
        "has_more": has_more, "next_cursors": next_cursors,
        "products": [{"id": str(p.id), "name": p.name, "sku": p.sku, "category": p.category,
            "unit": p.unit, "retail_price": p.retail_price,
            "purchase_price": p.purchase_price if can_read_costs else 0,
            "average_cost": p.average_cost if can_read_costs else 0,
            "wholesale_price": p.wholesale_price if can_read_costs else None,
            "stock_quantity": str(p.stock_quantity), "alert_threshold": str(p.alert_threshold),
            "archived": p.archived, "updated_at": p.updated_at.isoformat()} for p in products],
        "sales": [{"id": str(s.id), "operation_id": str(s.operation_id),
            "customer_name": s.customer_name, "due_date": s.due_date.isoformat() if s.due_date else None,
            "total_amount": s.total_amount, "amount_paid": s.amount_paid,
            "balance_due": s.total_amount - s.amount_paid, "payment_method": s.payment_method.value,
            "occurred_at": s.occurred_at.isoformat(), "created_at": s.created_at.isoformat(),
            "items": [{"product_id": str(item.product_id), "product_name": item.product_name,
                "quantity": str(item.quantity), "unit_price": item.unit_price,
                **({"unit_cost": item.unit_cost} if workspace.allows("products.read") else {})}
                for item in s.items]} for s in sales],
        "purchases": [{"id": str(p.id), "operation_id": str(p.operation_id),
            "supplier_name": p.supplier_name, "total_amount": p.total_amount, "amount_paid": p.amount_paid,
            "balance_due": p.total_amount - p.amount_paid, "occurred_at": p.occurred_at.isoformat(),
            "created_at": p.created_at.isoformat(),
            "items": [{"product_id": str(item.product_id), "product_name": item.product_name,
                "quantity": str(item.quantity), "unit_cost": item.unit_cost} for item in p.items]}
            for p in purchases],
        "expenses": [{"id": str(e.id), "operation_id": str(e.operation_id), "label": e.label,
            "category": e.category, "amount": e.amount, "note": e.note,
            "occurred_at": e.occurred_at.isoformat(), "created_at": e.created_at.isoformat()} for e in expenses],
        "conflicts": [{"operation_id": str(c.operation_id), "entity_type": c.entity_type,
            "reason": c.reason, "status": c.status} for c in conflicts]}

