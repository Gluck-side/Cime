import uuid
import httpx
from datetime import date, datetime, time, timedelta, timezone
from decimal import Decimal
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import AuthenticatedProfile, CurrentProfile
from app.config import settings
from app.db import get_db
from app.models import Expense, Product, Profile, Purchase, PurchaseItem, Sale, SaleItem, StockMovement
from app.plans import assert_limit
from app.schemas import (ExpenseCreate, ExpenseRead, ProductCreate, ProductRead,
                         ProductUpdate, PurchaseCreate, PurchaseRead, SaleCreate, SaleRead,
                         StockAdjustment, SummaryRead, TemporaryPasswordChange)
from app.workspace_routes import ActiveWorkspace, require_workspace_permission

router = APIRouter(prefix="/api/v1", tags=["activité"])


def _sale_read(sale: Sale) -> SaleRead:
    return SaleRead(id=sale.id, operation_id=sale.operation_id, occurred_at=sale.occurred_at,
        customer_name=sale.customer_name, due_date=sale.due_date, total_amount=sale.total_amount,
        amount_paid=sale.amount_paid, balance_due=sale.total_amount - sale.amount_paid,
        payment_method=sale.payment_method)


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
        product.stock_quantity = Decimal(product.stock_quantity) - line.quantity
        db.add(SaleItem(workspace_id=workspace.id, created_by=profile.id, sale_id=sale.id,
            product_id=product.id, product_name=product.name,
            quantity=line.quantity, unit_price=unit_price, unit_cost=product.average_cost))
        db.add(StockMovement(user_id=profile.id, workspace_id=workspace.id, created_by=profile.id,
            product_id=product.id, operation_id=uuid.uuid4(),
            kind="sale", quantity_delta=-line.quantity, unit_cost=product.average_cost))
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
            balance_due=existing.total_amount-existing.amount_paid)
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
        balance_due=purchase.total_amount-purchase.amount_paid)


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


@router.get("/summary/daily", response_model=SummaryRead)
def daily_summary(profile: CurrentProfile, workspace: ActiveWorkspace, db: Session = Depends(get_db),
                  day: date | None = None):
    for permission in ("sales.read", "purchases.read", "expenses.read"):
        require_workspace_permission(workspace, permission)
    zone = ZoneInfo("Africa/Ouagadougou")
    local_day = day or datetime.now(zone).date()
    start = datetime.combine(local_day, time.min, zone).astimezone(timezone.utc)
    end = start + timedelta(days=1)
    sales = db.scalars(select(Sale).where(Sale.workspace_id == workspace.id,
        Sale.occurred_at >= start, Sale.occurred_at < end)).all()
    sale_ids = [sale.id for sale in sales]
    items = db.scalars(select(SaleItem).where(SaleItem.sale_id.in_(sale_ids))).all() if sale_ids else []
    expenses = db.scalars(select(Expense).where(Expense.workspace_id == workspace.id,
        Expense.occurred_at >= start, Expense.occurred_at < end)).all()
    purchases = db.scalars(select(Purchase).where(Purchase.workspace_id == workspace.id,
        Purchase.occurred_at >= start, Purchase.occurred_at < end)).all()
    revenue = sum(s.total_amount for s in sales)
    received = sum(s.amount_paid for s in sales)
    receivables = sum(s.total_amount - s.amount_paid for s in sales)
    cost = sum(int(Decimal(item.quantity) * item.unit_cost) for item in items)
    expense_total = sum(expense.amount for expense in expenses)
    purchases_paid = sum(purchase.amount_paid for purchase in purchases)
    gross = revenue - cost
    return SummaryRead(date_local=local_day.isoformat(), revenue=revenue, cash_received=received,
        receivables_created=receivables, purchases_paid=purchases_paid, operating_expenses=expense_total,
        gross_profit_estimate=gross, estimated_profit=gross-expense_total,
        cash_net_flow_day=received-purchases_paid-expense_total, sales_count=len(sales))
