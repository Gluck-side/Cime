import hashlib
import hmac
import json
import uuid
from decimal import Decimal

import pytest

from sqlalchemy import select, func

from app.config import settings
from app.models import PaymentStatus, Subscription, SubscriptionPayment
from app.yengapay import amount_matches, valid_checkout_url, verify_webhook_signature


def signature(body: bytes, secret: str) -> str:
    return hmac.new(secret.encode(), body, hashlib.sha256).hexdigest()


def signed_payload(payload: dict, secret: str) -> str:
    canonical = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode()
    return signature(canonical, secret)


def test_webhook_signature_uses_constant_time_digest_check():
    body = b'{"event":"payment.success"}'
    assert verify_webhook_signature(body, signature(body, "secret"), "secret")
    assert not verify_webhook_signature(body, "bad", "secret")
    assert not verify_webhook_signature(body, None, "secret")


def test_checkout_url_only_accepts_https_provider_checkout():
    assert valid_checkout_url("https://checkout.yengapay.com/checkout/token")
    assert not valid_checkout_url("http://checkout.yengapay.com/checkout/token")
    assert not valid_checkout_url("https://attacker.example/checkout/token")


@pytest.mark.parametrize("value", [3000, "3000", Decimal("3000.00")])
def test_amount_matches_accepts_exact_integer_xof_values(value):
    assert amount_matches(value, 3000)


@pytest.mark.parametrize("value", [3000.5, "3000.9", True, "NaN", None, "invalid"])
def test_amount_matches_rejects_fractional_boolean_or_invalid_values(value):
    assert not amount_matches(value, 3000)


def test_signed_yengapay_webhook_activates_once_and_duplicate_is_idempotent(client, database, monkeypatch):
    secret = "webhook-test-secret"
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", secret)
    settings.cache_clear()
    user_id = uuid.uuid4()
    db = database()
    db.add(SubscriptionPayment(user_id=user_id, amount=3000, payment_method="yengapay",
        reference="GLUCK-test-1", plan_code="basic", months=1,
        provider_payment_id="provider-payment-1", status=PaymentStatus.pending))
    db.commit()
    db.close()
    body = json.dumps({"event": "payment.success", "data": {"id": "provider-payment-1",
        "reference": "GLUCK-test-1", "paymentAmount": 3000, "currency": "XOF"}},
        separators=(",", ":")).encode()
    headers = {"content-type": "application/json", "x-webhook-hash": signature(body, secret)}
    first = client.post("/api/v1/webhooks/yengapay", content=body, headers=headers)
    second = client.post("/api/v1/webhooks/yengapay", content=body, headers=headers)
    assert first.status_code == 200 and first.json()["processed"] is True
    assert second.json()["duplicate"] is True
    db = database()
    assert db.scalar(select(func.count()).select_from(Subscription).where(Subscription.user_id == user_id)) == 1
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == "GLUCK-test-1"))
    assert payment.status is PaymentStatus.verified
    db.close()
    settings.cache_clear()


@pytest.mark.parametrize("amount", [3000.5, "3000.9", True])
def test_signed_webhook_rejects_amount_that_is_not_exact_xof(client, database, monkeypatch, amount):
    secret = "webhook-test-secret"
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", secret)
    settings.cache_clear()
    reference = f"GLUCK-fraction-{uuid.uuid4()}"
    user_id = uuid.uuid4()
    db = database()
    db.add(SubscriptionPayment(user_id=user_id, amount=3000, payment_method="yengapay",
        reference=reference, plan_code="basic", months=1,
        provider_payment_id="provider-fractional", status=PaymentStatus.pending))
    db.commit()
    db.close()
    body = json.dumps({"event": "payment.success", "data": {"id": "provider-fractional",
        "reference": reference, "paymentAmount": amount, "currency": "XOF"}},
        separators=(",", ":")).encode()
    response = client.post("/api/v1/webhooks/yengapay", content=body, headers={
        "content-type": "application/json", "x-webhook-hash": signature(body, secret)})
    assert response.status_code == 422
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.user_id == user_id)) == 0
    db.close()
    settings.cache_clear()


def test_paydunya_transport_failure_keeps_payment_pending_and_returns_reference(
        client, database, monkeypatch):
    settings.cache_clear()
    from app.paydunya import PayDunyaTransportError
    async def fail_to_create(**_kwargs):
        raise PayDunyaTransportError("Sandbox transport unavailable")
    monkeypatch.setattr("app.payment_routes.create_invoice", fail_to_create)
    response = client.post("/api/v1/subscription/payment-intents", json={"plan_code": "basic", "months": 1})
    assert response.status_code == 503
    assert response.json()["detail"]["code"] == "payment_status_unknown"
    reference = response.json()["detail"]["reference"]
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert payment.payment_method == "paydunya"
    assert payment.workspace_id is not None
    assert payment.provider_payment_id is None
    db.close()
    settings.cache_clear()


def test_paydunya_sandbox_invoice_response_is_validated_without_provider_network(
        client, database, monkeypatch):
    settings.cache_clear()
    async def synthetic_invoice(**kwargs):
        assert kwargs["amount"] == 3000
        assert kwargs["plan_code"] == "basic"
        return {"token": "test_synthetic_token",
            "checkout_url": "https://app.paydunya.com/sandbox-checkout/invoice/test_synthetic_token"}
    monkeypatch.setattr("app.payment_routes.create_invoice", synthetic_invoice)
    response = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 1})
    assert response.status_code == 200
    assert response.json()["status"] == "PENDING"
    assert response.json()["provider_payment_id"] == "test_synthetic_token"
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == response.json()["reference"]))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert payment.payment_method == "paydunya"
    assert payment.workspace_id is not None
    assert payment.checkout_url == "https://app.paydunya.com/sandbox-checkout/invoice/test_synthetic_token"
    db.close()
    settings.cache_clear()


def test_paydunya_annual_checkout_uses_discounted_ten_month_total(
        client, database, monkeypatch):
    settings.cache_clear()
    captured = {}

    async def synthetic_invoice(**kwargs):
        captured.update(kwargs)
        return {"token": "annual_sandbox_token",
            "checkout_url": "https://app.paydunya.com/sandbox-checkout/invoice/annual_sandbox_token"}

    monkeypatch.setattr("app.payment_routes.create_invoice", synthetic_invoice)
    response = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 12})
    assert response.status_code == 200, response.text
    assert response.json()["amount"] == 30000
    assert captured["months"] == 12 and captured["amount"] == 30000
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == response.json()["reference"]))
    assert payment is not None and payment.amount == 30000
    assert payment.plan_snapshot["monthly_price"] == 3000
    db.close()
    settings.cache_clear()


def test_signed_non_success_yengapay_event_does_not_activate_subscription(
        client, database, monkeypatch):
    secret = "webhook-test-secret"
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", secret)
    settings.cache_clear()
    reference = f"GLUCK-pending-{uuid.uuid4()}"
    user_id = uuid.uuid4()
    db = database()
    db.add(SubscriptionPayment(user_id=user_id, amount=3000, payment_method="yengapay",
        reference=reference, plan_code="basic", months=1,
        provider_payment_id="provider-pending", status=PaymentStatus.pending))
    db.commit()
    db.close()
    body = json.dumps({"event": "payment.failed", "data": {"id": "provider-pending",
        "reference": reference, "paymentAmount": 3000, "currency": "XOF"}},
        separators=(",", ":")).encode()
    response = client.post("/api/v1/webhooks/yengapay", content=body, headers={
        "content-type": "application/json", "x-webhook-hash": signature(body, secret)})
    assert response.status_code == 200
    assert response.json()["processed"] is False
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.user_id == user_id)) == 0
    db.close()
    settings.cache_clear()


def test_official_root_webhook_verifies_json_stringify_and_gross_amount(
        client, database, monkeypatch):
    secret = "webhook-test-secret"
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", secret)
    settings.cache_clear()
    reference = f"GLUCK-official-{uuid.uuid4()}"
    user_id = uuid.uuid4()
    db = database()
    db.add(SubscriptionPayment(user_id=user_id, amount=3000, payment_method="yengapay",
        reference=reference, plan_code="basic", months=1,
        provider_payment_id="intent-official-1", status=PaymentStatus.pending))
    db.commit()
    db.close()
    payload = {
        "transId": "transaction-official-1", "apiEnv": "test",
        "paymentStatus": "DONE", "paymentIntentId": "intent-official-1",
        "paymentAmount": 2925, "paymentFees": 75, "paymentGrossAmount": 3000,
        "reference": reference, "currency": "XOF",
    }
    body = json.dumps(payload, ensure_ascii=False, indent=2).encode()
    response = client.post("/api/v1/webhooks/yengapay", content=body, headers={
        "content-type": "application/json", "x-webhook-hash": signed_payload(payload, secret)})
    assert response.status_code == 200, response.text
    assert response.json()["processed"] is True
    duplicate = client.post("/api/v1/webhooks/yengapay", content=body, headers={
        "content-type": "application/json", "x-webhook-hash": signed_payload(payload, secret)})
    assert duplicate.status_code == 200 and duplicate.json()["duplicate"] is True
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference))
    assert payment is not None and payment.status is PaymentStatus.verified
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.user_id == user_id)) == 1
    db.close()
    settings.cache_clear()


def test_official_webhook_rejects_wrong_gross_even_when_net_matches_quote(
        client, database, monkeypatch):
    secret = "webhook-test-secret"
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", secret)
    settings.cache_clear()
    reference = f"GLUCK-gross-{uuid.uuid4()}"
    user_id = uuid.uuid4()
    db = database()
    db.add(SubscriptionPayment(user_id=user_id, amount=3000, payment_method="yengapay",
        reference=reference, plan_code="basic", months=1,
        provider_payment_id="intent-gross-1", status=PaymentStatus.pending))
    db.commit()
    db.close()
    payload = {
        "transId": "transaction-gross-1", "paymentStatus": "DONE",
        "paymentIntentId": "intent-gross-1", "paymentAmount": 3000,
        "paymentGrossAmount": 2900, "reference": reference, "currency": "XOF",
    }
    response = client.post("/api/v1/webhooks/yengapay",
        content=json.dumps(payload, indent=1).encode(), headers={
            "content-type": "application/json", "x-webhook-hash": signed_payload(payload, secret)})
    assert response.status_code == 422
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.user_id == user_id)) == 0
    db.close()
    settings.cache_clear()


@pytest.mark.parametrize(("field", "value", "expected_status"), [
    ("reference", "GLUCK-OTHER-ORDER", 404),
    ("paymentIntentId", "intent-other", 404),
    ("currency", "USD", 422),
])
def test_official_webhook_rejects_wrong_reference_intent_or_currency(
        client, database, monkeypatch, field, value, expected_status):
    secret = "webhook-test-secret"
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", secret)
    settings.cache_clear()
    reference = f"GLUCK-integrity-{uuid.uuid4()}"
    user_id = uuid.uuid4()
    db = database()
    db.add(SubscriptionPayment(user_id=user_id, amount=3000, payment_method="yengapay",
        reference=reference, plan_code="basic", months=1,
        provider_payment_id="intent-integrity-1", status=PaymentStatus.pending))
    db.commit()
    db.close()
    payload = {
        "transId": "transaction-integrity-1", "paymentStatus": "DONE",
        "paymentIntentId": "intent-integrity-1", "paymentAmount": 2925,
        "paymentGrossAmount": 3000, "reference": reference, "currency": "XOF",
    }
    payload[field] = value
    response = client.post("/api/v1/webhooks/yengapay",
        content=json.dumps(payload, indent=1).encode(), headers={
            "content-type": "application/json", "x-webhook-hash": signed_payload(payload, secret)})
    assert response.status_code == expected_status
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.user_id == user_id)) == 0
    db.close()
    settings.cache_clear()
