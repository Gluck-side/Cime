import uuid
from datetime import datetime, timezone

import pytest
from fastapi import HTTPException
from sqlalchemy import select

from app.models import PaymentMethod, Profile, Product, Role, Sale, SaleItem, SalePayment, Workspace, WorkspaceType
from app.routers import record_sale_payment
from app.schemas import SalePaymentCreate
from app.workspace_routes import WorkspaceContext


def _sale_context(db):
    user = Profile(id=uuid.uuid4(), role=Role.merchant)
    db.add(user)
    db.flush()
    workspace_type = WorkspaceType(code="business", label="Commerce", enabled=True)
    workspace = Workspace(id=uuid.uuid4(), workspace_type="business", name="Épicerie test",
        owner_user_id=user.id, created_by=user.id)
    db.add_all([workspace_type, workspace])
    db.flush()
    sale = Sale(id=uuid.uuid4(), user_id=user.id, workspace_id=workspace.id,
        created_by=user.id, operation_id=uuid.uuid4(), customer_name="Aminata",
        due_date=datetime.now(timezone.utc), total_amount=150000, amount_paid=50000,
        payment_method=PaymentMethod.cash)
    db.add(sale)
    db.commit()
    context = WorkspaceContext(id=workspace.id, owner_user_id=user.id,
        role="owner", is_owner=True, permissions=frozenset())
    return user, workspace, sale, context


def test_partial_customer_payment_updates_balance_and_is_idempotent(database):
    db = database()
    user, workspace, sale, context = _sale_context(db)
    operation_id = uuid.uuid4()
    payload = SalePaymentCreate(sale_id=sale.id, operation_id=operation_id,
        amount=60000, payment_method="cash", note="Versement du client")
    result = record_sale_payment(sale.id, payload, user, context, db)
    assert result.balance_due == 40000
    assert result.amount == 60000
    assert db.get(Sale, sale.id).amount_paid == 110000

    duplicate = record_sale_payment(sale.id, payload, user, context, db)
    assert duplicate.id == result.id
    assert db.get(Sale, sale.id).amount_paid == 110000
    assert len(db.scalars(select(SalePayment).where(SalePayment.sale_id == sale.id)).all()) == 1
    db.close()


def test_customer_payment_cannot_exceed_remaining_balance_or_cross_workspace(database):
    db = database()
    user, workspace, sale, context = _sale_context(db)
    with pytest.raises(HTTPException) as too_much:
        record_sale_payment(sale.id, SalePaymentCreate(sale_id=sale.id,
            operation_id=uuid.uuid4(), amount=100001), user, context, db)
    assert too_much.value.status_code == 422
    other_context = WorkspaceContext(id=uuid.uuid4(), owner_user_id=user.id,
        role="owner", is_owner=True, permissions=frozenset())
    with pytest.raises(HTTPException) as not_found:
        record_sale_payment(sale.id, SalePaymentCreate(sale_id=sale.id,
            operation_id=uuid.uuid4(), amount=1000), user, other_context, db)
    assert not_found.value.status_code == 404
    assert db.get(Sale, sale.id).amount_paid == 50000
    db.close()
