import hashlib
import hmac
import json
import uuid
from decimal import Decimal

import httpx
import pytest

from sqlalchemy import select, func

from app.config import settings
from app.models import PaymentStatus, Subscription, SubscriptionPayment
from app.yengapay import amount_matches, valid_checkout_url, verify_webhook_signature


def signature(body: bytes, secret: str) -> str:
    return hmac.new(secret.encode(), body, hashlib.sha256).hexdigest()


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


def test_provider_transport_failure_keeps_payment_pending_and_returns_reference(
        client, database, monkeypatch):
    monkeypatch.setenv("YENGAPAY_API_KEY", "sandbox-test-key")
    monkeypatch.setenv("YENGAPAY_ORGANIZATION_ID", "sandbox-group")
    monkeypatch.setenv("YENGAPAY_PROJECT_ID", "sandbox-project")
    settings.cache_clear()

    class FailingClient:
        def __init__(self, timeout):
            self.timeout = timeout

        async def __aenter__(self):
            return self

        async def __aexit__(self, *_args):
            return None

        async def post(self, *_args, **_kwargs):
            raise httpx.ConnectError("sandbox transport unavailable")

    monkeypatch.setattr("app.yengapay.httpx.AsyncClient", FailingClient)
    response = client.post("/api/v1/subscription/payment-intents", json={"plan_code": "basic", "months": 1})
    assert response.status_code == 503
    assert response.json()["detail"]["code"] == "payment_status_unknown"
    reference = response.json()["detail"]["reference"]
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert payment.provider_payment_id is None
    db.close()
    settings.cache_clear()


def test_synthetic_payment_intent_response_is_validated_without_provider_network(
        client, database, monkeypatch):
    monkeypatch.setenv("YENGAPAY_API_KEY", "synthetic-test-key")
    monkeypatch.setenv("YENGAPAY_ORGANIZATION_ID", "synthetic-group")
    monkeypatch.setenv("YENGAPAY_PROJECT_ID", "synthetic-project")
    settings.cache_clear()

    class SyntheticClient:
        def __init__(self, timeout):
            self.timeout = timeout

        async def __aenter__(self):
            return self

        async def __aexit__(self, *_args):
            return None

        async def post(self, url, headers, json):
            assert url.endswith("/groups/synthetic-group/payment-intent/synthetic-project")
            assert headers["x-api-key"] == "synthetic-test-key"
            assert json["paymentAmount"] == 3000
            return httpx.Response(201, json={
                "id": "synthetic-provider-id",
                "checkoutPageUrlWithPaymentToken": "https://checkout.yengapay.com/checkout/synthetic-token",
                "paymentAmount": 3000,
                "currency": "XOF",
                "status": "PENDING",
            })

    monkeypatch.setattr("app.yengapay.httpx.AsyncClient", SyntheticClient)
    response = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 1})
    assert response.status_code == 200
    assert response.json()["status"] == "PENDING"
    assert response.json()["provider_payment_id"] == "synthetic-provider-id"
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == response.json()["reference"]))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert payment.checkout_url == "https://checkout.yengapay.com/checkout/synthetic-token"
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
