import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import select

from app.auth import current_profile
from app.models import (AdminAuditLog, PaymentStatus, Profile, Role, Subscription,
                        SubscriptionPayment, SubscriptionStatus)


def _customer(client, database):
    admin = client.current_user
    admin.role = Role.admin
    customer = Profile(id=uuid.uuid4(), phone_number="+22670000002", full_name="Abonné test")
    db = database()
    stored_admin = db.get(Profile, admin.id)
    assert stored_admin is not None
    stored_admin.role = Role.admin
    db.add(customer)
    db.commit()
    db.close()
    client.app.dependency_overrides[current_profile] = lambda: customer
    return admin, customer


def test_public_catalog_matches_presentation_prices_and_quotas(client):
    response = client.get("/api/v1/subscription/plans")
    assert response.status_code == 200
    plans = {row["code"]: row for row in response.json()["plans"]}
    expected = {
        "discovery": (0, 5, 15, 5, 3, 10),
        "basic": (3000, 25, 150, 15, 3650, 60),
        "standard": (7500, 60, 500, 25, 3650, 160),
        "complete": (15000, 150, 1500, 50, 3650, 300),
    }
    for code, values in expected.items():
        row = plans[code]
        assert (row["monthly_price"], row["max_products"], row["max_operations_month"],
                row["max_open_credits"], row["history_days"], row["voice_minutes"]) == values


def test_customer_can_request_manual_subscription_payment_and_admin_approves_with_audit(
        client, database):
    admin, customer = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 2, "amount": 6000,
        "payment_method": "orange_money", "reference": "MOBILE-TXN-2026-01",
    })
    assert request.status_code == 201
    assert request.json()["status"] == "pending"
    client.app.dependency_overrides[current_profile] = lambda: admin
    approved = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Référence et montant vérifiés",
    })
    assert approved.status_code == 200
    assert approved.json()["status"] == "verified"
    replay = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Double validation interdite",
    })
    assert replay.status_code == 409
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "MOBILE-TXN-2026-01"))
    sub = db.scalar(select(Subscription).where(Subscription.user_id == customer.id))
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "subscription.payment_approved"))
    assert payment is not None and payment.status is PaymentStatus.verified
    assert sub is not None and sub.plan_code == "basic" and sub.grace_days == 7
    assert payment.subscription_id == sub.id
    assert audit is not None and audit.actor_id == admin.id
    db.close()


def test_customer_payment_request_checks_price_reference_and_active_plan_policy(client, database):
    _, customer = _customer(client, database)
    wrong_amount = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 1, "amount": 2999,
        "payment_method": "wave", "reference": "TXN-WRONG-AMOUNT",
    })
    assert wrong_amount.status_code == 422
    payload = {"plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "wave", "reference": "TXN-UNIQUE-REF"}
    assert client.post("/api/v1/subscription/payment-requests", json=payload).status_code == 201
    duplicate = client.post("/api/v1/subscription/payment-requests", json=payload)
    assert duplicate.status_code == 409
    db = database()
    db.add(Subscription(user_id=customer.id, plan_code="basic", status=SubscriptionStatus.active,
        started_at=datetime.now(timezone.utc),
        expires_at=datetime.now(timezone.utc) + timedelta(days=25), grace_days=7))
    db.commit()
    db.close()
    switch = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "standard", "months": 1, "amount": 7500,
        "payment_method": "wave", "reference": "TXN-PLAN-SWITCH"})
    assert switch.status_code == 409
    assert switch.json()["detail"]["code"] == "plan_change_policy_unconfigured"


def test_admin_rejects_manual_payment_and_records_audit(client, database):
    admin, _ = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "standard", "months": 1, "amount": 7500,
        "payment_method": "moov_money", "reference": "TXN-REJECT-001"})
    assert request.status_code == 201
    client.app.dependency_overrides[current_profile] = lambda: admin
    response = client.post(f"/api/v1/admin/payments/{request.json()['id']}/reject", json={
        "justification": "Preuve de paiement non reçue"})
    assert response.status_code == 200
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "TXN-REJECT-001"))
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "subscription.payment_rejected"))
    assert payment is not None and payment.status is PaymentStatus.rejected
    assert audit is not None and audit.actor_id == admin.id
    assert db.scalar(select(Subscription).where(Subscription.user_id == payment.user_id)) is None
    db.close()


def test_admin_cannot_manually_approve_provider_payment(client, database):
    admin, customer = _customer(client, database)
    db = database()
    payment = SubscriptionPayment(user_id=customer.id, amount=3000,
        payment_method="yengapay", reference="YENGA-PROVIDER-ONLY",
        plan_code="basic", months=1, status=PaymentStatus.pending)
    db.add(payment)
    db.commit()
    payment_id = payment.id
    db.close()
    client.app.dependency_overrides[current_profile] = lambda: admin
    response = client.post(f"/api/v1/admin/payments/{payment_id}/approve", json={
        "justification": "Le fournisseur doit vérifier cette transaction"})
    assert response.status_code == 409
    db = database()
    stored = db.get(SubscriptionPayment, payment_id)
    assert stored is not None and stored.status is PaymentStatus.pending
    assert db.scalar(select(Subscription).where(Subscription.user_id == customer.id)) is None
    db.close()


def test_admin_approval_rechecks_amount_and_current_plan_availability(client, database):
    admin, customer = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "orange_money", "reference": "TXN-APPROVAL-RECHECK"})
    assert request.status_code == 201
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "TXN-APPROVAL-RECHECK"))
    assert payment is not None
    payment.amount = 2999
    db.commit()
    db.close()
    client.app.dependency_overrides[current_profile] = lambda: admin
    response = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Le montant stocké doit correspondre au tarif de la formule"})
    assert response.status_code == 409
    assert response.json()["detail"]["code"] == "payment_amount_mismatch"
