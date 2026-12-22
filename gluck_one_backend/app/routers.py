import uuid
import httpx
from datetime import date, datetime, time, timedelta, timezone
from decimal import Decimal
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.auth import AuthenticatedPrincipal, AuthenticatedProfile, CurrentProfile
from app.config import settings
from app.db import get_db
from app.models import (Expense, OperationCancellation, PlatformSetting, Product, Profile,
                        RevokedAuthSession,
                        Purchase, PurchaseItem, Sale, SaleItem, SalePayment, StockMovement,
                        SupplierOrder, SupplierOrderItem, CustomerOrder,
                        CustomerOrderItem, CustomerOrderPayment, PaymentMethod)
from app.notifications import reconcile_stock_alert
from app.plans import assert_limit
from app.schemas import (ExpenseCreate, ExpenseRead, ExpenseUpdate, ProductCreate, ProductRead,
                         OperationCancellationCreate, ProductUpdate, PurchaseCreate, PurchaseRead,
                         SaleCreate, SaleRead, SalePaymentCreate, SalePaymentRead,
                         SupplierOrderCreate, SupplierOrderUpdate,
                         CustomerOrderCreate, CustomerOrderUpdate, CustomerOrderPaymentCreate,
                         StockAdjustment, SummaryRead, TemporaryPasswordChange)
from app.workspace_routes import ActiveWorkspace, require_workspace_permission

router = APIRouter(prefix="/api/v1", tags=["activité"])


@router.post("/auth/logout")
def revoke_current_session(principal: AuthenticatedPrincipal,
                           db: Session = Depends(get_db)) -> dict[str, bool]:
    """Deny this access-token session at the API before the client clears it."""
    expires_at = datetime.fromtimestamp(principal.expires_at, timezone.utc)
    revocation = db.get(RevokedAuthSession, principal.session_id)
    if revocation is None:
        db.add(RevokedAuthSession(session_id=principal.session_id,
                                  user_id=principal.id, expires_at=expires_at))
    else:
        if revocation.user_id != principal.id:
            raise HTTPException(401, {"code": "invalid_session", "message": "Session invalide."})
        if revocation.expires_at < expires_at:
            revocation.expires_at = expires_at
    db.commit()
    return {"revoked": True}


def _sale_read(sale: Sale) -> SaleRead:
    return SaleRead(id=sale.id, operation_id=sale.operation_id, occurred_at=sale.occurred_at,
        customer_name=sale.customer_name, due_date=sale.due_date, total_amount=sale.total_amount,
        amount_paid=sale.amount_paid, balance_due=sale.total_amount - sale.amount_paid,
        payment_method=sale.payment_method, cancelled_at=sale.cancelled_at)


def _cancellation_window_hours(db: Session) -> int:
    setting = db.get(PlatformSetting, "operation_cancellation_window_hours")
    try:
        hours = int(setting.value) if setting else 10
    except (TypeError, ValueError):
        hours = 10
    return hours if 1 <= hours <= 72 else 10


def _ensure_cancellable(occurred_at: datetime, hours: int) -> None:
    now = datetime.now(timezone.utc)
    timestamp = occurred_at if occurred_at.tzinfo else occurred_at.replace(tzinfo=timezone.utc)
    elapsed = now - timestamp
    if elapsed.total_seconds() < 0 or elapsed > timedelta(hours=hours):
        raise HTTPException(409, {"code": "cancellation_window_expired",
            "message": f"L’annulation est possible pendant {hours} heures après l’opération."})


def _validate_refund(payload: OperationCancellationCreate, amount_paid: int) -> None:
    if payload.refund_amount > amount_paid:
        raise HTTPException(422, {"code": "refund_exceeds_paid_amount",
            "message": "Le remboursement déclaré dépasse le montant réellement encaissé ou payé."})
    if payload.refund_amount and payload.refund_method is None:
        raise HTTPException(422, {"code": "refund_method_required",
            "message": "Indiquez le moyen utilisé pour le remboursement réellement effectué."})


@router.get("/me")
def read_me(profile: AuthenticatedProfile) -> dict[str, str | bool]:
    return {"id": str(profile.id), "name": profile.full_name or "",
            "role": profile.role.value, "must_change_pin": profile.must_change_pin}


@router.post("/me/change-password")
def change_temporary_password(
    payload: TemporaryPasswordChange,
    profile: AuthenticatedProfile,
    db: Session = Depends(get_db),
) -> dict[str, bool | str]:
    account = db.scalar(select(Profile).where(Profile.id == profile.id).with_for_update())
    if account is None:
        raise HTTPException(404, {"code": "account_not_found", "message": "Compte introuvable."})
    if not account.must_change_pin:
        raise HTTPException(409, {
            "code": "password_change_not_required",
            "message": "Aucun mot de passe temporaire ne doit être remplacé.",
        })
    cfg = settings()
    if not cfg.supabase_service_role_key:
        raise HTTPException(503, {
            "code": "auth_admin_unconfigured",
            "message": "La mise à jour sécurisée du compte n’est pas configurée.",
        })
    key = cfg.supabase_service_role_key.get_secret_value()
    try:
        response = httpx.put(
            f"{cfg.supabase_url.rstrip('/')}/auth/v1/admin/users/{profile.id}",
            headers={"apikey": key, "Authorization": f"Bearer {key}"},
            json={"password": payload.new_password.get_secret_value()},
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as exc:
        raise HTTPException(502, {
            "code": "auth_admin_failed",
            "message": "Le mot de passe n’a pas pu être mis à jour. Réessayez.",
        }) from exc
    account.must_change_pin = False
    db.commit()
    return {"status": "updated", "must_change_pin": False}


@router.get("/products", response_model=list[ProductRead])
def list_products(profile: CurrentProfile, workspace: ActiveWorkspace,
                  db: Session = Depends(get_db), q: str | None = Query(default=None, max_length=100),
                  include_archived: bool = False):
    require_workspace_permission(workspace, "products.read")
    stmt = select(Product).where(Product.workspace_id == workspace.id)
    if not include_archived:
        stmt = stmt.where(Product.archived.is_(False))
    if q:
        stmt = stmt.where(Product.name.ilike(f"%{q.strip()}%"))
    return list(db.scalars(stmt.order_by(Product.name)).all())


@router.post("/products", response_model=ProductRead, status_code=201)
def create_product(payload: ProductCreate, profile: CurrentProfile, workspace: ActiveWorkspace,
                   db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "products.write")
    assert_limit(profile, db, "products", workspace.id)
    if payload.id:
        existing = db.scalar(select(Product).where(Product.id == payload.id, Product.workspace_id == workspace.id))
        if existing:
            return existing
    product = Product(id=payload.id or uuid.uuid4(), user_id=profile.id,
        workspace_id=workspace.id, created_by=profile.id,
        **payload.model_dump(exclude={"id"}), average_cost=payload.purchase_price)
    db.add(product)
    db.flush()
    if product.stock_quantity > 0:
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(),
            kind="opening", quantity_delta=product.stock_quantity, unit_cost=product.average_cost,
            note="Stock initial"))
    reconcile_stock_alert(db, product)
    db.commit()
    db.refresh(product)
    return product


@router.patch("/products/{product_id}", response_model=ProductRead)
def update_product(product_id: uuid.UUID, payload: ProductUpdate, profile: CurrentProfile,
                   workspace: ActiveWorkspace,
                   db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "products.write")
    product = db.scalar(select(Product).where(Product.id == product_id, Product.workspace_id == workspace.id))
    if product is None:
        raise HTTPException(404, "Produit introuvable.")
    for key, value in payload.model_dump(exclude_unset=True).items():
        setattr(product, key, value)
    reconcile_stock_alert(db, product)
    db.commit()
    db.refresh(product)
    return product


@router.post("/products/{product_id}/stock-adjustments", status_code=201)
def adjust_stock(product_id: uuid.UUID, payload: StockAdjustment, profile: CurrentProfile,
                 workspace: ActiveWorkspace,
                 db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "stock.write")
    prior = db.scalar(select(StockMovement).where(StockMovement.workspace_id == workspace.id,
        StockMovement.operation_id == payload.operation_id))
    if prior:
        return {"id": str(prior.id), "duplicate": True}
    product = db.scalar(select(Product).where(Product.id == product_id,
        Product.workspace_id == workspace.id).with_for_update())
    if product is None:
        raise HTTPException(404, "Produit introuvable.")
    updated = Decimal(product.stock_quantity) + payload.quantity_delta
    if updated < 0:
        raise HTTPException(409, "Le stock ne peut pas devenir négatif.")
    product.stock_quantity = updated
    movement = StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
        product_id=product.id,
        operation_id=payload.operation_id, kind="adjustment", quantity_delta=payload.quantity_delta,
        unit_cost=product.average_cost, note=payload.note.strip())
    db.add(movement)
    reconcile_stock_alert(db, product)
    db.commit()
    return {"id": str(movement.id), "stock_quantity": str(updated), "duplicate": False}


@router.post("/sales", response_model=SaleRead, status_code=201)
def create_sale(payload: SaleCreate, profile: CurrentProfile, workspace: ActiveWorkspace,
                db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "sales.write")
    existing = db.scalar(select(Sale).where(Sale.workspace_id == workspace.id,
        Sale.operation_id == payload.operation_id))
    if existing:
        return _sale_read(existing)
    assert_limit(profile, db, "operations", workspace.id)

    prepared = []
    stock_needed: dict[uuid.UUID, Decimal] = {}
    total = 0
    for line in payload.items:
        product = db.scalar(select(Product).where(Product.id == line.product_id,
            Product.workspace_id == workspace.id, Product.archived.is_(False)).with_for_update())
        if product is None:
            raise HTTPException(404, "Un produit est introuvable.")
        unit_price = line.unit_price if line.unit_price is not None else product.retail_price
        line_total = int(line.quantity * unit_price)
        total += line_total
        stock_needed[product.id] = stock_needed.get(product.id, Decimal("0")) + line.quantity
        prepared.append((product, line, unit_price))
    for product, _, _ in prepared:
        if Decimal(product.stock_quantity) < stock_needed[product.id]:
            raise HTTPException(409, f"Stock insuffisant pour {product.name}.")
    if payload.amount_paid > total:
        raise HTTPException(422, "Le montant reçu dépasse le total de la vente.")
    balance = total - payload.amount_paid
    if balance and not payload.customer_name:
        raise HTTPException(422, "Indiquez le nom du client pour enregistrer le crédit.")
    if balance and payload.due_date is None:
        raise HTTPException(422, "Indiquez l’échéance du paiement différé.")
    if balance:
        assert_limit(profile, db, "credits", workspace.id)

    sale = Sale(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
        operation_id=payload.operation_id, total_amount=total,
        amount_paid=payload.amount_paid, payment_method=payload.payment_method,
        customer_name=payload.customer_name, due_date=payload.due_date,
        occurred_at=payload.occurred_at or datetime.now(timezone.utc))
    db.add(sale)
    db.flush()
    for product, line, unit_price in prepared:
        db.add(SaleItem(workspace_id=workspace.id, created_by=profile.id, sale_id=sale.id,
            product_id=product.id, product_name=product.name,
            quantity=line.quantity, unit_price=unit_price, unit_cost=product.average_cost))
        product.stock_quantity = Decimal(product.stock_quantity) - line.quantity
        reconcile_stock_alert(db, product)
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(),
            kind="sale", quantity_delta=-line.quantity, unit_cost=product.average_cost))
    if payload.amount_paid > 0:
        db.add(SalePayment(workspace_id=workspace.id, sale_id=sale.id,
            user_id=profile.id, created_by=profile.id, operation_id=payload.operation_id,
            amount=payload.amount_paid, payment_method=payload.payment_method,
            note="Règlement initial à la vente"))
    db.commit()
    db.refresh(sale)
    return _sale_read(sale)


@router.get("/sales", response_model=list[SaleRead])
def list_sales(profile: CurrentProfile, workspace: ActiveWorkspace, db: Session = Depends(get_db),
               limit: int = Query(default=100, ge=1, le=500)):
    require_workspace_permission(workspace, "sales.read")
    rows = db.scalars(select(Sale).where(Sale.workspace_id == workspace.id)
        .order_by(Sale.occurred_at.desc()).limit(limit)).all()
    return [_sale_read(row) for row in rows]


def _sale_payment_read(payment: SalePayment, sale: Sale) -> SalePaymentRead:
    return SalePaymentRead(id=payment.id, operation_id=payment.operation_id,
        sale_id=payment.sale_id, amount=payment.amount, payment_method=payment.payment_method,
        paid_at=payment.paid_at, balance_due=sale.total_amount-sale.amount_paid)


def _supplier_order_read(order: SupplierOrder) -> dict:
    items = [{"product_id": str(item.product_id), "product_name": item.product_name,
              "quantity": str(item.quantity), "unit_cost": item.unit_cost}
             for item in order.items]
    total = sum(int(Decimal(item["quantity"]) * item["unit_cost"]) for item in items)
    return {"id": str(order.id), "operation_id": str(order.operation_id),
        "supplier_name": order.supplier_name,
        "expected_delivery_at": order.expected_delivery_at.isoformat() if order.expected_delivery_at else None,
        "deposit_amount": order.deposit_amount, "total_amount": total,
        "balance_due": total-order.deposit_amount, "status": order.status,
        "created_at": order.created_at.isoformat(),
        "updated_at": order.updated_at.isoformat(),
        "received_at": order.received_at.isoformat() if order.received_at else None,
        "purchase_id": str(order.purchase_id) if order.purchase_id else None,
        "items": items}


def _customer_order_read(order: CustomerOrder) -> dict:
    payments = [{"id": str(p.id), "operation_id": str(p.operation_id),
                 "amount": p.amount, "payment_method": p.payment_method.value,
                 "paid_at": p.paid_at.isoformat()} for p in order.payments]
    items = [{"product_id": str(item.product_id), "product_name": item.product_name,
              "quantity": str(item.quantity), "unit_price": item.unit_price}
             for item in order.items]
    paid = sum(row["amount"] for row in payments)
    return {"id": str(order.id), "operation_id": str(order.operation_id),
        "customer_name": order.customer_name, "total_amount": order.total_amount,
        "amount_paid": paid, "balance_due": order.total_amount-paid,
        "expected_delivery_at": order.expected_delivery_at.isoformat() if order.expected_delivery_at else None,
        "due_date": order.due_date.isoformat() if order.due_date else None,
        "status": order.status, "created_at": order.created_at.isoformat(),
        "updated_at": order.updated_at.isoformat(),
        "delivered_at": order.delivered_at.isoformat() if order.delivered_at else None,
        "sale_id": str(order.sale_id) if order.sale_id else None,
        "items": items, "payments": payments}


def _prepare_supplier_order_items(payload_items, profile, workspace, db):
    prepared = []
    total = 0
    for line in payload_items:
        product = db.scalar(select(Product).where(Product.id == line.product_id,
            Product.workspace_id == workspace.id, Product.archived.is_(False)).with_for_update())
        if product is None:
            raise HTTPException(404, "Un produit de la commande est introuvable.")
        total += int(line.quantity * line.unit_cost)
        prepared.append((product, line))
    return prepared, total


@router.get("/supplier-orders")
def list_supplier_orders(profile: CurrentProfile, workspace: ActiveWorkspace,
                         db: Session = Depends(get_db), limit: int = Query(default=100, ge=1, le=500)):
    require_workspace_permission(workspace, "purchases.read")
    rows = db.scalars(select(SupplierOrder).where(SupplierOrder.workspace_id == workspace.id)
        .order_by(SupplierOrder.created_at.desc()).limit(limit)).all()
    return [_supplier_order_read(row) for row in rows]


@router.post("/supplier-orders", status_code=201)
def create_supplier_order(payload: SupplierOrderCreate, profile: CurrentProfile,
                          workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "purchases.write")
    existing = db.scalar(select(SupplierOrder).where(
        SupplierOrder.workspace_id == workspace.id,
        SupplierOrder.operation_id == payload.operation_id))
    if existing:
        return _supplier_order_read(existing)
    assert_limit(profile, db, "operations", workspace.id)
    prepared, total = _prepare_supplier_order_items(payload.items, profile, workspace, db)
    if payload.deposit_amount > total:
        raise HTTPException(422, "L’acompte dépasse le montant estimé de la commande.")
    order = SupplierOrder(id=payload.operation_id, workspace_id=workspace.id, user_id=profile.id,
        created_by=profile.id, operation_id=payload.operation_id,
        supplier_name=payload.supplier_name.strip(),
        expected_delivery_at=payload.expected_delivery_at,
        deposit_amount=payload.deposit_amount)
    db.add(order)
    db.flush()
    for product, line in prepared:
        db.add(SupplierOrderItem(order_id=order.id, product_id=product.id,
            product_name=product.name, quantity=line.quantity, unit_cost=line.unit_cost))
    db.commit()
    db.refresh(order)
    return _supplier_order_read(order)


@router.patch("/supplier-orders/{order_id}")
def update_supplier_order(order_id: uuid.UUID, payload: SupplierOrderUpdate,
                          profile: CurrentProfile, workspace: ActiveWorkspace,
                          db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "purchases.write")
    order = db.scalar(select(SupplierOrder).where(
        SupplierOrder.id == order_id, SupplierOrder.workspace_id == workspace.id).with_for_update())
    if order is None:
        raise HTTPException(404, "Commande fournisseur introuvable.")
    if order.status != "pending":
        raise HTTPException(409, "Une commande ne peut être modifiée qu’avant sa réception.")
    changes = payload.model_dump(exclude_unset=True)
    prepared = None
    total = sum(int(item.quantity * item.unit_cost) for item in order.items)
    if "items" in changes and changes["items"] is not None:
        prepared, total = _prepare_supplier_order_items(payload.items, profile, workspace, db)
    deposit = changes.get("deposit_amount", order.deposit_amount)
    if deposit > total:
        raise HTTPException(422, "L’acompte dépasse le montant estimé de la commande.")
    if "supplier_name" in changes and changes["supplier_name"] is not None:
        order.supplier_name = changes["supplier_name"].strip()
    if "expected_delivery_at" in changes:
        order.expected_delivery_at = changes["expected_delivery_at"]
    if "deposit_amount" in changes and changes["deposit_amount"] is not None:
        order.deposit_amount = changes["deposit_amount"]
    if prepared is not None:
        order.items.clear()
        db.flush()
        for product, line in prepared:
            order.items.append(SupplierOrderItem(product_id=product.id,
                product_name=product.name, quantity=line.quantity, unit_cost=line.unit_cost))
    db.commit()
    db.refresh(order)
    return _supplier_order_read(order)


@router.post("/supplier-orders/{order_id}/receive")
def receive_supplier_order(order_id: uuid.UUID, profile: CurrentProfile,
                           workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "purchases.write")
    order = db.scalar(select(SupplierOrder).where(
        SupplierOrder.id == order_id, SupplierOrder.workspace_id == workspace.id).with_for_update())
    if order is None:
        raise HTTPException(404, "Commande fournisseur introuvable.")
    if order.status == "received" and order.purchase_id:
        return {"status": "received", "purchase_id": str(order.purchase_id), "duplicate": True}
    if order.status != "pending":
        raise HTTPException(409, "Cette commande n’est plus en attente de réception.")
    prepared = []
    total = 0
    for line in order.items:
        product = db.scalar(select(Product).where(Product.id == line.product_id,
            Product.workspace_id == workspace.id, Product.archived.is_(False)).with_for_update())
        if product is None:
            raise HTTPException(409, "Un produit de cette commande est introuvable ou archivé.")
        total += int(line.quantity * line.unit_cost)
        prepared.append((product, line))
    if order.deposit_amount > total:
        raise HTTPException(409, "L’acompte enregistré dépasse le montant final; corrigez la commande avant réception.")
    assert_limit(profile, db, "operations", workspace.id)
    now = datetime.now(timezone.utc)
    purchase = Purchase(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
        operation_id=order.operation_id, supplier_name=order.supplier_name,
        total_amount=total, amount_paid=order.deposit_amount, occurred_at=now)
    db.add(purchase)
    db.flush()
    for product, line in prepared:
        old_qty = Decimal(product.stock_quantity)
        new_qty = old_qty + line.quantity
        if new_qty:
            product.average_cost = int((old_qty * product.average_cost + line.quantity * line.unit_cost) / new_qty)
        product.purchase_price = line.unit_cost
        product.stock_quantity = new_qty
        reconcile_stock_alert(db, product)
        db.add(PurchaseItem(workspace_id=workspace.id, created_by=profile.id,
            purchase_id=purchase.id, product_id=product.id,
            product_name=product.name, quantity=line.quantity, unit_cost=line.unit_cost))
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(), kind="purchase",
            quantity_delta=line.quantity, unit_cost=line.unit_cost,
            note=f"Réception commande fournisseur {order.id}"))
    order.status = "received"
    order.received_at = now
    order.purchase_id = purchase.id
    db.commit()
    return {"status": "received", "purchase_id": str(purchase.id), "duplicate": False}


@router.post("/supplier-orders/{order_id}/cancel")
def cancel_supplier_order(order_id: uuid.UUID, profile: CurrentProfile,
                          workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "purchases.write")
    order = db.scalar(select(SupplierOrder).where(
        SupplierOrder.id == order_id, SupplierOrder.workspace_id == workspace.id).with_for_update())
    if order is None:
        raise HTTPException(404, "Commande fournisseur introuvable.")
    if order.status == "cancelled":
        return {"status": "cancelled", "duplicate": True}
    if order.status != "pending":
        raise HTTPException(409, "Une commande déjà reçue ne peut pas être annulée ici.")
    order.status = "cancelled"
    db.commit()
    return {"status": "cancelled", "duplicate": False,
        "message": "Commande annulée. Un éventuel remboursement d’acompte doit être consigné séparément."}


@router.get("/customer-orders")
def list_customer_orders(profile: CurrentProfile, workspace: ActiveWorkspace,
                         db: Session = Depends(get_db), limit: int = Query(default=100, ge=1, le=500)):
    require_workspace_permission(workspace, "sales.read")
    rows = db.scalars(select(CustomerOrder).where(CustomerOrder.workspace_id == workspace.id)
        .order_by(CustomerOrder.created_at.desc()).limit(limit)).all()
    return [_customer_order_read(row) for row in rows]


@router.post("/customer-orders", status_code=201)
def create_customer_order(payload: CustomerOrderCreate, profile: CurrentProfile,
                          workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "sales.write")
    existing = db.scalar(select(CustomerOrder).where(
        CustomerOrder.workspace_id == workspace.id,
        CustomerOrder.operation_id == payload.operation_id))
    if existing:
        return _customer_order_read(existing)
    assert_limit(profile, db, "operations", workspace.id)
    prepared = []
    total = 0
    for line in payload.items:
        product = db.scalar(select(Product).where(Product.id == line.product_id,
            Product.workspace_id == workspace.id, Product.archived.is_(False)))
        if product is None:
            raise HTTPException(404, "Un produit de la commande est introuvable.")
        unit_price = line.unit_price if line.unit_price is not None else product.retail_price
        total += int(line.quantity * unit_price)
        prepared.append((product, line, unit_price))
    if payload.deposit_amount > total:
        raise HTTPException(422, "L’acompte dépasse le montant total de la commande.")
    order = CustomerOrder(id=payload.operation_id, user_id=profile.id, workspace_id=workspace.id,
        created_by=profile.id, operation_id=payload.operation_id,
        customer_name=payload.customer_name.strip(), total_amount=total,
        expected_delivery_at=payload.expected_delivery_at,
        due_date=payload.due_date or payload.expected_delivery_at)
    db.add(order)
    db.flush()
    for product, line, unit_price in prepared:
        db.add(CustomerOrderItem(order_id=order.id, product_id=product.id,
            product_name=product.name, quantity=line.quantity,
            unit_price=unit_price, unit_cost=product.average_cost))
    if payload.deposit_amount > 0:
        db.add(CustomerOrderPayment(workspace_id=workspace.id, order_id=order.id,
            user_id=profile.id, created_by=profile.id, operation_id=payload.operation_id,
            amount=payload.deposit_amount, payment_method=payload.deposit_method))
    db.commit()
    db.refresh(order)
    return _customer_order_read(order)


@router.patch("/customer-orders/{order_id}")
def update_customer_order(order_id: uuid.UUID, payload: CustomerOrderUpdate,
                          profile: CurrentProfile, workspace: ActiveWorkspace,
                          db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "sales.write")
    order = db.scalar(select(CustomerOrder).where(
        CustomerOrder.id == order_id, CustomerOrder.workspace_id == workspace.id).with_for_update())
    if order is None:
        raise HTTPException(404, "Commande client introuvable.")
    if order.status != "pending":
        raise HTTPException(409, "Cette commande n’est plus modifiable.")
    changes = payload.model_dump(exclude_unset=True)
    if "customer_name" in changes and changes["customer_name"] is not None:
        order.customer_name = changes["customer_name"].strip()
    if "expected_delivery_at" in changes:
        previous_delivery = order.expected_delivery_at
        next_delivery = changes["expected_delivery_at"]
        if order.due_date == previous_delivery:
            order.due_date = next_delivery
        order.expected_delivery_at = next_delivery
    if "due_date" in changes:
        order.due_date = changes["due_date"]
    db.commit()
    db.refresh(order)
    return _customer_order_read(order)


@router.post("/customer-orders/{order_id}/payments", status_code=201)
def add_customer_order_payment(order_id: uuid.UUID, payload: CustomerOrderPaymentCreate,
                               profile: CurrentProfile, workspace: ActiveWorkspace,
                               db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "sales.write")
    order = db.scalar(select(CustomerOrder).where(
        CustomerOrder.id == order_id, CustomerOrder.workspace_id == workspace.id).with_for_update())
    if order is None:
        raise HTTPException(404, "Commande client introuvable.")
    existing = db.scalar(select(CustomerOrderPayment).where(
        CustomerOrderPayment.workspace_id == workspace.id,
        CustomerOrderPayment.operation_id == payload.operation_id))
    if existing:
        if existing.order_id != order.id:
            raise HTTPException(409, "Cette opération de paiement est déjà utilisée pour une autre commande.")
        return {"id": str(existing.id), "amount": existing.amount, "duplicate": True}
    if order.status == "cancelled":
        raise HTTPException(409, "Un règlement ne peut pas être ajouté à une commande annulée.")
    paid = db.scalar(select(func.coalesce(func.sum(CustomerOrderPayment.amount), 0)).where(
        CustomerOrderPayment.order_id == order.id)) or 0
    balance = order.total_amount - int(paid)
    if payload.amount > balance:
        raise HTTPException(422, f"Le paiement dépasse le solde de {balance} FCFA.")
    delivered_sale = None
    if order.status == "delivered":
        if order.sale_id is None:
            raise HTTPException(409, "La vente liée à cette commande livrée est introuvable.")
        delivered_sale = db.scalar(select(Sale).where(
            Sale.id == order.sale_id, Sale.workspace_id == workspace.id).with_for_update())
        if delivered_sale is None or delivered_sale.cancelled_at is not None:
            raise HTTPException(409, "La vente liée à cette commande n’accepte plus de règlement.")
        sale_balance = delivered_sale.total_amount - delivered_sale.amount_paid
        if payload.amount > sale_balance:
            raise HTTPException(422,
                f"Le paiement dépasse le solde de la vente ({sale_balance} FCFA).")
    payment = CustomerOrderPayment(workspace_id=workspace.id, order_id=order.id,
        user_id=profile.id, created_by=profile.id, operation_id=payload.operation_id,
        amount=payload.amount, payment_method=payload.payment_method)
    db.add(payment)
    if delivered_sale is not None:
        delivered_sale.amount_paid += payload.amount
        db.add(SalePayment(workspace_id=workspace.id, sale_id=delivered_sale.id,
            user_id=profile.id, created_by=profile.id, operation_id=payload.operation_id,
            amount=payload.amount, payment_method=payload.payment_method,
            note=f"Règlement commande client {order.id}"))
    db.commit()
    return {"id": str(payment.id), "amount": payment.amount, "duplicate": False}


@router.post("/customer-orders/{order_id}/deliver")
def deliver_customer_order(order_id: uuid.UUID, profile: CurrentProfile,
                            workspace: ActiveWorkspace, db: Session = Depends(get_db),
                            delivery_payment: int = Query(default=0, ge=0),
                            payment_method: str = Query(default="cash")):
    require_workspace_permission(workspace, "sales.write")
    order = db.scalar(select(CustomerOrder).where(
        CustomerOrder.id == order_id, CustomerOrder.workspace_id == workspace.id).with_for_update())
    if order is None:
        raise HTTPException(404, "Commande client introuvable.")
    if order.status == "delivered" and order.sale_id:
        return {"status": "delivered", "sale_id": str(order.sale_id), "duplicate": True}
    if order.status != "pending":
        raise HTTPException(409, "Cette commande n’est plus en attente de livraison.")
    try:
        method = PaymentMethod(payment_method)
    except ValueError as exc:
        raise HTTPException(422, "Mode de paiement invalide.") from exc
    payments = db.scalars(select(CustomerOrderPayment).where(
        CustomerOrderPayment.order_id == order.id).order_by(CustomerOrderPayment.paid_at).with_for_update()).all()
    paid_before = sum(payment.amount for payment in payments)
    if delivery_payment > order.total_amount - paid_before:
        raise HTTPException(422, "Le paiement à la livraison dépasse le solde de la commande.")
    delivery_order_payment = None
    if delivery_payment:
        delivery_order_payment = CustomerOrderPayment(workspace_id=workspace.id, order_id=order.id,
            user_id=profile.id, created_by=profile.id, operation_id=uuid.uuid4(),
            amount=delivery_payment, payment_method=method)
        db.add(delivery_order_payment)
        paid_before += delivery_payment
    balance = order.total_amount - paid_before
    if balance:
        assert_limit(profile, db, "credits", workspace.id)
    assert_limit(profile, db, "operations", workspace.id)
    lines = db.scalars(select(CustomerOrderItem).where(
        CustomerOrderItem.order_id == order.id).order_by(CustomerOrderItem.product_id).with_for_update()).all()
    products: dict[uuid.UUID, Product] = {}
    needed: dict[uuid.UUID, Decimal] = {}
    for line in lines:
        product = db.scalar(select(Product).where(Product.id == line.product_id,
            Product.workspace_id == workspace.id, Product.archived.is_(False)).with_for_update())
        if product is None:
            raise HTTPException(409, "Un produit de cette commande est introuvable ou archivé.")
        products[product.id] = product
        needed[product.id] = needed.get(product.id, Decimal("0")) + Decimal(line.quantity)
    for product_id, quantity in needed.items():
        if Decimal(products[product_id].stock_quantity) < quantity:
            raise HTTPException(409, f"Stock insuffisant pour livrer {products[product_id].name}.")
    now = datetime.now(timezone.utc)
    sale = Sale(workspace_id=workspace.id, user_id=profile.id, created_by=profile.id,
        operation_id=order.operation_id, occurred_at=now, customer_name=order.customer_name,
        due_date=order.due_date or (now if balance else None), total_amount=order.total_amount,
        amount_paid=paid_before,
        payment_method=method if delivery_payment else (payments[-1].payment_method if payments else PaymentMethod.cash))
    db.add(sale)
    db.flush()
    for line in lines:
        product = products[line.product_id]
        product.stock_quantity = Decimal(product.stock_quantity) - Decimal(line.quantity)
        reconcile_stock_alert(db, product)
        db.add(SaleItem(workspace_id=workspace.id, created_by=profile.id,
            sale_id=sale.id, product_id=product.id, product_name=line.product_name,
            quantity=line.quantity, unit_price=line.unit_price, unit_cost=line.unit_cost))
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(), kind="sale",
            quantity_delta=-Decimal(line.quantity), unit_cost=line.unit_cost,
            note=f"Livraison commande client {order.id}"))
    for payment in payments:
        db.add(SalePayment(workspace_id=workspace.id, sale_id=sale.id,
            user_id=payment.user_id, created_by=payment.created_by,
            operation_id=payment.operation_id, amount=payment.amount,
            payment_method=payment.payment_method, note="Paiement avant/à la livraison de la commande"))
    if delivery_order_payment is not None:
        db.add(SalePayment(workspace_id=workspace.id, sale_id=sale.id,
            user_id=profile.id, created_by=profile.id,
            operation_id=delivery_order_payment.operation_id, amount=delivery_payment,
            payment_method=method, note="Paiement reçu à la livraison"))
    order.status = "delivered"
    order.delivered_at = now
    order.sale_id = sale.id
    db.commit()
    return {"status": "delivered", "sale_id": str(sale.id),
        "delivered_at": now.isoformat(), "amount_paid": paid_before,
        "balance_due": balance, "duplicate": False}


@router.post("/sales/{sale_id}/payments", response_model=SalePaymentRead, status_code=201)
def record_sale_payment(sale_id: uuid.UUID, payload: SalePaymentCreate,
                        profile: CurrentProfile, workspace: ActiveWorkspace,
                        db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "sales.write")
    sale = db.scalar(select(Sale).where(or_(Sale.id == sale_id,
        Sale.operation_id == sale_id),
        Sale.workspace_id == workspace.id).with_for_update())
    if sale is None:
        raise HTTPException(404, "Vente introuvable dans cet espace.")
    if payload.sale_id != sale.id:
        raise HTTPException(422, "Le règlement doit viser la vente sélectionnée.")
    existing = db.scalar(select(SalePayment).where(
        SalePayment.workspace_id == workspace.id,
        SalePayment.operation_id == payload.operation_id))
    if existing:
        return _sale_payment_read(existing, sale)
    if sale.cancelled_at is not None:
        raise HTTPException(409, "Cette vente est annulée; aucun règlement ne peut être ajouté.")
    balance = sale.total_amount-sale.amount_paid
    if payload.amount > balance:
        raise HTTPException(422, {"code": "sale_payment_exceeds_balance",
            "message": f"Le règlement dépasse le solde restant de {balance} FCFA."})
    sale.amount_paid += payload.amount
    payment = SalePayment(workspace_id=workspace.id, sale_id=sale.id,
        user_id=profile.id, created_by=profile.id, operation_id=payload.operation_id,
        amount=payload.amount, payment_method=payload.payment_method,
        note=payload.note.strip() if payload.note else None)
    db.add(payment)
    db.commit()
    db.refresh(payment)
    db.refresh(sale)
    return _sale_payment_read(payment, sale)


@router.post("/purchases", response_model=PurchaseRead, status_code=201)
def create_purchase(payload: PurchaseCreate, profile: CurrentProfile, workspace: ActiveWorkspace,
                    db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "purchases.write")
    existing = db.scalar(select(Purchase).where(Purchase.workspace_id == workspace.id,
        Purchase.operation_id == payload.operation_id))
    if existing:
        return PurchaseRead(id=existing.id, operation_id=existing.operation_id,
            occurred_at=existing.occurred_at, supplier_name=existing.supplier_name,
            total_amount=existing.total_amount, amount_paid=existing.amount_paid,
            balance_due=existing.total_amount-existing.amount_paid, cancelled_at=existing.cancelled_at)
    assert_limit(profile, db, "operations", workspace.id)
    prepared = []
    total = 0
    for line in payload.items:
        product = db.scalar(select(Product).where(Product.id == line.product_id,
            Product.workspace_id == workspace.id, Product.archived.is_(False)).with_for_update())
        if product is None:
            raise HTTPException(404, "Un produit est introuvable.")
        line_total = int(line.quantity * line.unit_cost)
        total += line_total
        prepared.append((product, line, line_total))
    if payload.amount_paid > total:
        raise HTTPException(422, "Le montant payé dépasse le montant de l’achat.")
    purchase = Purchase(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
        operation_id=payload.operation_id,
        supplier_name=payload.supplier_name, total_amount=total, amount_paid=payload.amount_paid,
        occurred_at=payload.occurred_at or datetime.now(timezone.utc))
    db.add(purchase)
    db.flush()
    for product, line, _ in prepared:
        old_qty = Decimal(product.stock_quantity)
        new_qty = old_qty + line.quantity
        if new_qty:
            product.average_cost = int((old_qty * product.average_cost + line.quantity * line.unit_cost) / new_qty)
        product.purchase_price = line.unit_cost
        product.stock_quantity = new_qty
        reconcile_stock_alert(db, product)
        db.add(PurchaseItem(workspace_id=workspace.id, created_by=profile.id,
            purchase_id=purchase.id, product_id=product.id,
            product_name=product.name, quantity=line.quantity, unit_cost=line.unit_cost))
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(),
            kind="purchase", quantity_delta=line.quantity, unit_cost=line.unit_cost,
            note=f"Achat {purchase.id}"))
    db.commit()
    db.refresh(purchase)
    return PurchaseRead(id=purchase.id, operation_id=purchase.operation_id,
        occurred_at=purchase.occurred_at, supplier_name=purchase.supplier_name,
        total_amount=purchase.total_amount, amount_paid=purchase.amount_paid,
        balance_due=purchase.total_amount-purchase.amount_paid, cancelled_at=purchase.cancelled_at)


@router.post("/sales/{sale_id}/cancel")
def cancel_sale(sale_id: uuid.UUID, payload: OperationCancellationCreate,
                profile: CurrentProfile, workspace: ActiveWorkspace,
                db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "sales.write")
    sale = db.scalar(select(Sale).where(Sale.id == sale_id,
        Sale.workspace_id == workspace.id).with_for_update())
    if sale is None:
        raise HTTPException(404, "Vente introuvable dans cet espace.")
    if sale.cancelled_at is not None:
        raise HTTPException(409, "Cette vente est déjà annulée.")
    hours = _cancellation_window_hours(db)
    _ensure_cancellable(sale.occurred_at, hours)
    _validate_refund(payload, sale.amount_paid)
    items = db.scalars(select(SaleItem).where(SaleItem.sale_id == sale.id,
        SaleItem.workspace_id == workspace.id).order_by(SaleItem.product_id).with_for_update()).all()
    products = {}
    for item in items:
        product = db.scalar(select(Product).where(Product.id == item.product_id,
            Product.workspace_id == workspace.id).with_for_update())
        if product is None:
            raise HTTPException(409, "Un produit de cette vente est introuvable; aucune annulation n’a été enregistrée.")
        products[item.id] = product
    now = datetime.now(timezone.utc)
    sale.cancelled_at = now
    for item in items:
        product = products[item.id]
        product.stock_quantity = Decimal(product.stock_quantity) + item.quantity
        reconcile_stock_alert(db, product)
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(), kind="sale_return",
            quantity_delta=item.quantity, unit_cost=item.unit_cost,
            note=f"Retour/annulation vente {sale.id}: {payload.reason.strip()[:180]}"))
    db.add(OperationCancellation(workspace_id=workspace.id, operation_kind="sale",
        operation_id=sale.id, user_id=profile.id, created_by=profile.id,
        reason=payload.reason.strip(), refund_amount=payload.refund_amount,
        refund_method=payload.refund_method,
        refund_note=payload.refund_note.strip() if payload.refund_note else None))
    db.commit()
    return {"status": "cancelled", "operation_id": str(sale.id), "operation_kind": "sale",
        "cancelled_at": now, "refund_recorded": payload.refund_amount,
        "window_hours": hours,
        "message": "Annulation enregistrée. Le remboursement déclaré est consigné comme effectué par l’utilisateur."}


@router.post("/purchases/{purchase_id}/cancel")
def cancel_purchase(purchase_id: uuid.UUID, payload: OperationCancellationCreate,
                    profile: CurrentProfile, workspace: ActiveWorkspace,
                    db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "purchases.write")
    purchase = db.scalar(select(Purchase).where(or_(Purchase.id == purchase_id,
        Purchase.operation_id == purchase_id),
        Purchase.workspace_id == workspace.id).with_for_update())
    if purchase is None:
        raise HTTPException(404, "Achat introuvable dans cet espace.")
    if purchase.cancelled_at is not None:
        raise HTTPException(409, "Cet achat est déjà annulé.")
    hours = _cancellation_window_hours(db)
    _ensure_cancellable(purchase.occurred_at, hours)
    _validate_refund(payload, purchase.amount_paid)
    items = db.scalars(select(PurchaseItem).where(PurchaseItem.purchase_id == purchase.id,
        PurchaseItem.workspace_id == workspace.id).order_by(PurchaseItem.product_id).with_for_update()).all()
    products = {}
    for item in items:
        product = db.scalar(select(Product).where(Product.id == item.product_id,
            Product.workspace_id == workspace.id).with_for_update())
        if product is None or Decimal(product.stock_quantity) < item.quantity:
            raise HTTPException(409, {"code": "purchase_return_stock_unavailable",
                "message": "Le stock a déjà diminué. Corrigez le stock ou retournez les articles concernés avant d’annuler cet achat."})
        products[item.id] = product
    now = datetime.now(timezone.utc)
    purchase.cancelled_at = now
    for item in items:
        product = products[item.id]
        product.stock_quantity = Decimal(product.stock_quantity) - item.quantity
        reconcile_stock_alert(db, product)
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(), kind="purchase_return",
            quantity_delta=-item.quantity, unit_cost=item.unit_cost,
            note=f"Retour/annulation achat {purchase.id}: {payload.reason.strip()[:180]}"))
    db.add(OperationCancellation(workspace_id=workspace.id, operation_kind="purchase",
        operation_id=purchase.id, user_id=profile.id, created_by=profile.id,
        reason=payload.reason.strip(), refund_amount=payload.refund_amount,
        refund_method=payload.refund_method,
        refund_note=payload.refund_note.strip() if payload.refund_note else None))
    db.commit()
    return {"status": "cancelled", "operation_id": str(purchase.id), "operation_kind": "purchase",
        "cancelled_at": now, "refund_recorded": payload.refund_amount,
        "window_hours": hours,
        "message": "Annulation enregistrée. Le remboursement déclaré reçu est consigné par l’utilisateur."}


@router.post("/expenses", response_model=ExpenseRead, status_code=201)
def create_expense(payload: ExpenseCreate, profile: CurrentProfile, workspace: ActiveWorkspace,
                   db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "expenses.write")
    existing = db.scalar(select(Expense).where(Expense.workspace_id == workspace.id,
        Expense.operation_id == payload.operation_id))
    if existing:
        return existing
    assert_limit(profile, db, "operations", workspace.id)
    values = payload.model_dump()
    values["occurred_at"] = values["occurred_at"] or datetime.now(timezone.utc)
    expense = Expense(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id, **values)
    db.add(expense)
    db.commit()
    db.refresh(expense)
    return expense


@router.patch("/expenses/{expense_id}", response_model=ExpenseRead)
def update_expense(expense_id: uuid.UUID, payload: ExpenseUpdate,
                   profile: CurrentProfile, workspace: ActiveWorkspace,
                   db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "expenses.update")
    expense = db.scalar(select(Expense).where(
        Expense.id == expense_id, Expense.workspace_id == workspace.id).with_for_update())
    if expense is None:
        raise HTTPException(404, "Dépense introuvable dans cet espace.")
    created_at = expense.created_at
    if created_at.tzinfo is None:
        created_at = created_at.replace(tzinfo=timezone.utc)
    changes = payload.model_dump(exclude_unset=True)
    if datetime.now(timezone.utc) - created_at > timedelta(days=7):
        if all(getattr(expense, field) == value for field, value in changes.items()):
            return expense
        raise HTTPException(409, {"code": "expense_edit_window_expired",
            "message": "La modification est disponible pendant sept jours après l’enregistrement."})
    for field, value in changes.items():
        setattr(expense, field, value)
    db.commit()
    db.refresh(expense)
    return expense


@router.get("/summary/daily", response_model=SummaryRead)
def daily_summary(profile: CurrentProfile, workspace: ActiveWorkspace, db: Session = Depends(get_db),
                  day: date | None = None):
    for permission in ("sales.read", "purchases.read", "expenses.read"):
        require_workspace_permission(workspace, permission)
    zone = ZoneInfo("Africa/Ouagadougou")
    local_day = day or datetime.now(zone).date()
    start = datetime.combine(local_day, time.min, zone).astimezone(timezone.utc)
    end = start + timedelta(days=1)
    all_sales = db.scalars(select(Sale).where(Sale.workspace_id == workspace.id,
        Sale.occurred_at >= start, Sale.occurred_at < end)).all()
    sales = [sale for sale in all_sales if sale.cancelled_at is None]
    sale_ids = [sale.id for sale in sales]
    items = db.scalars(select(SaleItem).where(SaleItem.sale_id.in_(sale_ids))).all() if sale_ids else []
    expenses = db.scalars(select(Expense).where(Expense.workspace_id == workspace.id,
        Expense.occurred_at >= start, Expense.occurred_at < end)).all()
    all_purchases = db.scalars(select(Purchase).where(Purchase.workspace_id == workspace.id,
        Purchase.occurred_at >= start, Purchase.occurred_at < end)).all()
    purchases = [purchase for purchase in all_purchases if purchase.cancelled_at is None]
    cancellations = db.scalars(select(OperationCancellation).where(
        OperationCancellation.workspace_id == workspace.id,
        OperationCancellation.created_at >= start, OperationCancellation.created_at < end)).all()
    revenue = sum(s.total_amount for s in sales)
    sale_refunds = sum(c.refund_amount for c in cancellations if c.operation_kind == "sale")
    supplier_refunds = sum(c.refund_amount for c in cancellations if c.operation_kind == "purchase")
    received = sum(s.amount_paid for s in all_sales) - sale_refunds
    receivables = sum(s.total_amount - s.amount_paid for s in sales)
    cost = sum(int(Decimal(item.quantity) * item.unit_cost) for item in items)
    expense_total = sum(expense.amount for expense in expenses)
    purchases_paid = sum(purchase.amount_paid for purchase in all_purchases) - supplier_refunds
    gross = revenue - cost
    return SummaryRead(date_local=local_day.isoformat(), revenue=revenue, cash_received=received,
        receivables_created=receivables, purchases_paid=purchases_paid, operating_expenses=expense_total,
        gross_profit_estimate=gross, estimated_profit=gross-expense_total,
        cash_net_flow_day=received-purchases_paid-expense_total, sales_count=len(sales))
