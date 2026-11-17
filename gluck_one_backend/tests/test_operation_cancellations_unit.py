import uuid
from datetime import datetime, timedelta, timezone
from decimal import Decimal

import pytest
from fastapi import HTTPException
from sqlalchemy import select

from app.models import (OperationCancellation, PaymentMethod, PlatformSetting, Profile,
                       Product, Purchase, PurchaseItem, Role, Sale, SaleItem,
                       StockMovement, Workspace, WorkspaceType)
from app.routers import cancel_purchase, cancel_sale
from app.schemas import OperationCancellationCreate
from app.workspace_routes import WorkspaceContext


def _context(db):
    user = Profile(id=uuid.uuid4(), role=Role.merchant)
    db.add(user)
    db.flush()
    db.add(WorkspaceType(code="business", label="Commerce", enabled=True))
    workspace = Workspace(id=uuid.uuid4(), workspace_type="business", name="Épicerie test",
        owner_user_id=user.id, created_by=user.id)
    db.add(workspace)
    db.flush()
    context = WorkspaceContext(id=workspace.id, owner_user_id=user.id,
        role="owner", is_owner=True, permissions=frozenset())
    product = Product(id=uuid.uuid4(), user_id=user.id, workspace_id=workspace.id,
        created_by=user.id, name="Riz", unit="sac", purchase_price=10000,
        retail_price=15000, average_cost=10000, stock_quantity=Decimal("4"))
    db.add(product)
    db.flush()
    return user, workspace, context, product


def test_cancel_sale_restores_stock_and_records_only_actual_refund(database):
    db = database()
    user, workspace, context, product = _context(db)
    sale = Sale(id=uuid.uuid4(), user_id=user.id, created_by=user.id,
        workspace_id=workspace.id, operation_id=uuid.uuid4(), occurred_at=datetime.now(timezone.utc),
        customer_name="Aminata", total_amount=30000, amount_paid=20000,
        payment_method=PaymentMethod.cash)
    db.add(sale)
    db.flush()
    product.stock_quantity = Decimal("2")
    db.add(SaleItem(workspace_id=workspace.id, created_by=user.id, sale_id=sale.id,
        product_id=product.id, product_name=product.name, quantity=Decimal("2"),
        unit_price=15000, unit_cost=10000))
    db.commit()

    result = cancel_sale(sale.id, OperationCancellationCreate(reason="Client retourne le produit",
        refund_amount=5000, refund_method="cash"), user, context, db)

    assert result["refund_recorded"] == 5000
    assert db.get(Product, product.id).stock_quantity == Decimal("4")
    assert db.get(Sale, sale.id).cancelled_at is not None
    cancellation = db.scalar(select(OperationCancellation).where(
        OperationCancellation.operation_id == sale.id))
    assert cancellation.reason == "Client retourne le produit"
    assert cancellation.refund_amount == 5000
    movement = db.scalar(select(StockMovement).where(StockMovement.kind == "sale_return"))
    assert movement.quantity_delta == Decimal("2")
    with pytest.raises(HTTPException) as duplicate:
        cancel_sale(sale.id, OperationCancellationCreate(reason="Deuxième tentative"), user, context, db)
    assert duplicate.value.status_code == 409
    db.close()


def test_cancel_purchase_reduces_stock_and_refund_is_optional_but_explicit(database):
    db = database()
    user, workspace, context, product = _context(db)
    product.stock_quantity = Decimal("6")
    purchase = Purchase(id=uuid.uuid4(), user_id=user.id, created_by=user.id,
        workspace_id=workspace.id, operation_id=uuid.uuid4(), occurred_at=datetime.now(timezone.utc),
        supplier_name="Grossiste", total_amount=20000, amount_paid=10000)
    db.add(purchase)
    db.flush()
    db.add(PurchaseItem(workspace_id=workspace.id, created_by=user.id,
        purchase_id=purchase.id, product_id=product.id, product_name=product.name,
        quantity=Decimal("2"), unit_cost=10000))
    db.commit()

    result = cancel_purchase(purchase.id, OperationCancellationCreate(
        reason="Retour accepté par le fournisseur", refund_amount=0), user, context, db)

    assert result["refund_recorded"] == 0
    assert db.get(Product, product.id).stock_quantity == Decimal("4")
    assert db.get(Purchase, purchase.id).cancelled_at is not None
    assert db.scalar(select(OperationCancellation).where(
        OperationCancellation.operation_id == purchase.id)).refund_method is None
    db.close()


def test_purchase_cancellation_fails_if_stock_has_already_been_sold(database):
    db = database()
    user, workspace, context, product = _context(db)
    product.stock_quantity = Decimal("1")
    purchase = Purchase(id=uuid.uuid4(), user_id=user.id, created_by=user.id,
        workspace_id=workspace.id, operation_id=uuid.uuid4(), occurred_at=datetime.now(timezone.utc),
        total_amount=20000, amount_paid=0)
    db.add(purchase)
    db.flush()
    db.add(PurchaseItem(workspace_id=workspace.id, created_by=user.id,
        purchase_id=purchase.id, product_id=product.id, product_name=product.name,
        quantity=Decimal("2"), unit_cost=10000))
    db.commit()
    with pytest.raises(HTTPException) as unavailable:
        cancel_purchase(purchase.id, OperationCancellationCreate(reason="Article rendu"), user, context, db)
    assert unavailable.value.status_code == 409
    assert db.get(Purchase, purchase.id).cancelled_at is None
    assert db.get(Product, product.id).stock_quantity == Decimal("1")
    db.close()


def test_cancellation_window_defaults_to_ten_hours_and_can_be_configured(database):
    from app.routers import _cancellation_window_hours, _ensure_cancellable

    db = database()
    assert _cancellation_window_hours(db) == 10
    db.add(PlatformSetting(key="operation_cancellation_window_hours", value="3"))
    db.commit()
    assert _cancellation_window_hours(db) == 3
    with pytest.raises(HTTPException) as expired:
        _ensure_cancellable(datetime.now(timezone.utc) - timedelta(hours=4), 3)
    assert expired.value.status_code == 409
    db.close()
