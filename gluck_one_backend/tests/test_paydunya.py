import hashlib
import json
import uuid
import asyncio
from datetime import timedelta
from urllib.parse import urlencode

import httpx
import pytest
from pydantic import ValidationError
from sqlalchemy import func, select

from app.config import settings
from app.models import (AdminAuditLog, PaymentProviderSetting, PaymentStatus, Profile, Subscription, SubscriptionPayment,
                        SubscriptionPlan, WorkspaceMember)
from app.paydunya import (LIVE_API, SANDBOX_API, PayDunyaError, amount_matches,
                          confirm_invoice, create_invoice, valid_checkout_url,
                          verify_ipn_hash)
from app.plans import DEFAULT_PLANS
from app.workspace_routes import ensure_personal_workspace


def _configure(monkeypatch):
    monkeypatch.setenv("APP_ENV", "development")
    monkeypatch.setenv("PAYDUNYA_MODE", "test")
    monkeypatch.setenv("PAYDUNYA_LIVE_ENABLED", "false")
    monkeypatch.setenv("PAYDUNYA_CURRENCY", "XOF")
    monkeypatch.setenv("PAYDUNYA_MASTER_KEY", "sandbox-master-secret")
    monkeypatch.setenv("PAYDUNYA_PRIVATE_KEY", "sandbox-private-secret")
    monkeypatch.setenv("PAYDUNYA_TOKEN", "sandbox-app-token")
    settings.cache_clear()


def _configure_live(monkeypatch):
    monkeypatch.setenv("APP_ENV", "production")
    monkeypatch.setenv("DATABASE_URL", "postgresql+psycopg://db.example/gluck")
    monkeypatch.setenv("SUPABASE_URL", "https://project-ref.supabase.co")
    monkeypatch.setenv("SUPABASE_JWT_ISSUER", "https://project-ref.supabase.co/auth/v1")
    monkeypatch.setenv("SUPABASE_JWT_MODE", "jwks")
    monkeypatch.setenv("SUPABASE_SESSION_VALIDATION", "supabase_db")
    monkeypatch.setenv("CORS_ORIGINS", '["https://admin.example.com"]')
    monkeypatch.setenv("YENGAPAY_BASE_URL", "https://api.yengapay.com/api/v1")
    monkeypatch.setenv("PAYDUNYA_MODE", "live")
    monkeypatch.setenv("PAYDUNYA_LIVE_ENABLED", "true")
    monkeypatch.setenv("PAYDUNYA_CURRENCY", "XOF")
    monkeypatch.setenv("PAYDUNYA_MASTER_KEY", "live-test-master")
    monkeypatch.setenv("PAYDUNYA_PRIVATE_KEY", "live-test-private")
    monkeypatch.setenv("PAYDUNYA_TOKEN", "live-test-token")
    monkeypatch.setenv("PAYDUNYA_CALLBACK_URL", "https://api.example.com/api/v1/webhooks/paydunya")
    settings.cache_clear()


def _plan_row(code="basic"):
    plan = DEFAULT_PLANS[code]
    return SubscriptionPlan(code=plan.code, label=plan.label,
        description=plan.description, monthly_price=plan.monthly_price,
        billing_period=plan.billing_period, period_months=plan.period_months,
        sort_order=plan.sort_order, max_products=plan.max_products,
        max_operations_month=plan.max_operations_month,
        max_open_credits=plan.max_open_credits, history_days=plan.history_days,
        voice_minutes=plan.voice_minutes, max_members=plan.max_members,
        owner_counts_toward_member_limit=plan.owner_counts_toward_member_limit,
        features=plan.features, active=True)


def test_paydunya_only_accepts_sandbox_checkout_urls_and_exact_xof():
    assert valid_checkout_url("https://app.paydunya.com/sandbox-checkout/invoice/test")
    assert not valid_checkout_url("https://attacker.example/sandbox-checkout/invoice/test")
    assert not valid_checkout_url("http://app.paydunya.com/sandbox-checkout/invoice/test")
    assert amount_matches("3000.00", 3000)
    assert not amount_matches(3000.5, 3000)
    assert not amount_matches(True, 1)


def test_paydunya_ipn_hash_uses_documented_sha512_master_key():
    expected = hashlib.sha512(b"master").hexdigest()
    assert verify_ipn_hash(expected, "master")
    assert not verify_ipn_hash("bad", "master")
    assert not verify_ipn_hash(None, "master")


def test_paydunya_live_urls_are_distinct_and_strictly_validated():
    assert valid_checkout_url(
        "https://app.paydunya.com/sandbox-checkout/invoice/test_1234", "test", "test_1234")
    assert valid_checkout_url(
        "https://app.paydunya.com/checkout/invoice/live_1234", "live", "live_1234")
    assert not valid_checkout_url(
        "https://app.paydunya.com/checkout/invoice/live_1234", "test", "live_1234")
    assert not valid_checkout_url(
        "https://app.paydunya.com/checkout/invoice/live_1234/extra", "live")
    assert not valid_checkout_url(
        "https://app.paydunya.com/checkout/invoice/live_1234?next=https://attacker.example", "live")
    assert not valid_checkout_url(
        "https://app.paydunya.com/checkout/invoice/other_1234", "live", "live_1234")


def test_paydunya_live_mode_is_rejected_without_both_production_gates(monkeypatch):
    monkeypatch.setenv("PAYDUNYA_MODE", "live")
    monkeypatch.setenv("PAYDUNYA_LIVE_ENABLED", "false")
    settings.cache_clear()
    with pytest.raises(ValidationError):
        settings()
    settings.cache_clear()

    monkeypatch.setenv("PAYDUNYA_LIVE_ENABLED", "true")
    monkeypatch.setenv("APP_ENV", "staging")
    with pytest.raises(ValidationError):
        settings()
    settings.cache_clear()


def test_production_sandbox_payment_intent_is_blocked_before_invoice_creation(
        client, database, monkeypatch):
    _configure(monkeypatch)
    monkeypatch.setenv("APP_ENV", "production")
    monkeypatch.setenv("DATABASE_URL", "postgresql+psycopg://db.example/gluck")
    monkeypatch.setenv("SUPABASE_URL", "https://project-ref.supabase.co")
    monkeypatch.setenv("SUPABASE_JWT_ISSUER", "https://project-ref.supabase.co/auth/v1")
    monkeypatch.setenv("SUPABASE_JWT_MODE", "jwks")
    monkeypatch.setenv("SUPABASE_SESSION_VALIDATION", "supabase_db")
    monkeypatch.setenv("CORS_ORIGINS", '["https://admin.example.com"]')
    monkeypatch.setenv("YENGAPAY_BASE_URL", "https://api.yengapay.com/api/v1")
    settings.cache_clear()
    calls = []

    async def fake_create_invoice(**kwargs):
        calls.append(kwargs)
        raise AssertionError("Aucune facture ne doit être créée en Sandbox en production")

    monkeypatch.setattr("app.payment_routes.create_invoice", fake_create_invoice)
    response = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 1})
    assert response.status_code == 503
    assert response.json()["detail"]["code"] == "live_payments_not_configured"
    assert calls == []
    db = database()
    assert db.query(SubscriptionPayment).count() == 0
    db.close()
    settings.cache_clear()


def test_production_live_payment_requires_separate_admin_enablement(
        client, database, monkeypatch):
    _configure_live(monkeypatch)
    db = database()
    db.add(PaymentProviderSetting(id=1, provider="paydunya", enabled=True))
    db.add(AdminAuditLog(actor_id=client.current_user.id,
        action="payment_provider.new_payments_toggled", target_id="paydunya",
        justification="Ancien réglage Sandbox, non valable pour Live.",
        old_value={"enabled_for_new_payments": False},
        new_value={"enabled_for_new_payments": True, "environment": "sandbox"}))
    db.commit()
    db.close()
    calls = []

    async def fake_create_invoice(**kwargs):
        calls.append(kwargs)
        raise AssertionError("Live doit rester désactivé sans réglage Super Admin explicite")

    monkeypatch.setattr("app.payment_routes.create_invoice", fake_create_invoice)
    response = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 1})
    assert response.status_code == 503
    assert response.json()["detail"]["code"] == "payment_provider_disabled"
    assert calls == []
    db = database()
    assert db.query(SubscriptionPayment).count() == 0
    db.close()
    settings.cache_clear()


def test_production_live_payment_intent_requires_both_gates_and_uses_annual_price(
        client, database, monkeypatch):
    _configure_live(monkeypatch)
    db = database()
    db.add(PaymentProviderSetting(id=1, provider="paydunya", enabled=True))
    db.add(AdminAuditLog(actor_id=client.current_user.id,
        action="payment_provider.new_payments_toggled", target_id="paydunya",
        justification="Activation explicite Live Super Admin simulée.",
        old_value={"enabled_for_new_payments": False},
        new_value={"enabled_for_new_payments": True, "environment": "live"}))
    db.commit()
    db.close()
    calls = []

    async def fake_create_invoice(**kwargs):
        calls.append(kwargs)
        return {"token": "live_1234",
            "checkout_url": "https://app.paydunya.com/checkout/invoice/live_1234"}

    monkeypatch.setattr("app.payment_routes.create_invoice", fake_create_invoice)
    response = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 12})
    assert response.status_code == 200, response.text
    assert response.json()["amount"] == 30000
    assert response.json()["currency"] == "XOF"
    assert calls[0]["months"] == 12
    assert calls[0]["amount"] == 30000
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.provider_payment_id == "live_1234"))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert payment.amount == 30000 and payment.months == 12
    db.close()
    settings.cache_clear()


def test_create_invoice_uses_official_sandbox_request_and_workspace_metadata(monkeypatch):
  async def run():
    _configure(monkeypatch)
    captured = {}

    class FakeClient:
        def __init__(self, timeout):
            assert timeout == 20

        async def __aenter__(self):
            return self

        async def __aexit__(self, *_args):
            return None

        async def post(self, url, headers, json):
            captured.update(url=url, headers=headers, body=json)
            return httpx.Response(200, json={"response_code": "00",
                "response_text": "https://app.paydunya.com/sandbox-checkout/invoice/test",
                "token": "test"})

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    result = await create_invoice(reference="GLUCK-1", workspace_id="workspace-1",
        plan_code="basic", months=1, amount=3000, description="Abonnement")
    assert captured["url"] == f"{SANDBOX_API}/checkout-invoice/create"
    assert captured["headers"]["PAYDUNYA-MASTER-KEY"] == "sandbox-master-secret"
    assert captured["body"]["invoice"]["total_amount"] == 3000
    assert captured["body"]["custom_data"] == {
        "gluck_reference": "GLUCK-1", "gluck_workspace_id": "workspace-1",
        "gluck_plan_code": "basic", "gluck_months": 1,
        "gluck_currency": "XOF"}
    assert result["token"] == "test"
    settings.cache_clear()
  asyncio.run(run())


def test_create_invoice_live_uses_production_api_and_checkout(monkeypatch):
  async def run():
    _configure_live(monkeypatch)
    captured = {}

    class FakeClient:
        def __init__(self, timeout):
            assert timeout == 20

        async def __aenter__(self): return self
        async def __aexit__(self, *_args): return None
        async def post(self, url, headers, json):
            captured.update(url=url, body=json)
            return httpx.Response(200, json={"response_code": "00",
                "response_text": "https://app.paydunya.com/checkout/invoice/live_1234",
                "token": "live_1234"})

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    result = await create_invoice(reference="GLUCK-1", workspace_id="workspace-1",
        plan_code="basic", months=12, amount=30000, description="Abonnement annuel")
    assert captured["url"] == f"{LIVE_API}/checkout-invoice/create"
    assert captured["body"]["invoice"]["total_amount"] == 30000
    assert result == {"token": "live_1234",
        "checkout_url": "https://app.paydunya.com/checkout/invoice/live_1234"}
    settings.cache_clear()
  asyncio.run(run())


def test_confirm_invoice_live_uses_production_status_endpoint(monkeypatch):
  async def run():
    _configure_live(monkeypatch)
    expected_hash = hashlib.sha512(b"live-test-master").hexdigest()
    captured = {}

    class FakeClient:
        def __init__(self, timeout): pass
        async def __aenter__(self): return self
        async def __aexit__(self, *_args): return None
        async def get(self, url, headers):
            captured["url"] = url
            return httpx.Response(200, json={"response_code": "00",
                "hash": expected_hash, "status": "pending", "mode": "live",
                "invoice": {"token": "live_1234", "total_amount": 30000,
                    "currency": "XOF"}})

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    result = await confirm_invoice("live_1234")
    assert captured["url"] == f"{LIVE_API}/checkout-invoice/confirm/live_1234"
    assert result["status"] == "pending"
    settings.cache_clear()
  asyncio.run(run())


def test_confirm_invoice_rejects_provider_environment_mismatch(monkeypatch):
  async def run():
    _configure(monkeypatch)
    expected_hash = hashlib.sha512(b"sandbox-master-secret").hexdigest()

    class FakeClient:
        def __init__(self, timeout): pass
        async def __aenter__(self): return self
        async def __aexit__(self, *_args): return None
        async def get(self, _url, headers):
            return httpx.Response(200, json={"response_code": "00",
                "hash": expected_hash, "status": "completed", "mode": "live",
                "invoice": {"token": "test", "total_amount": 3000}})

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    with pytest.raises(PayDunyaError, match="mode.*ne correspond pas"):
        await confirm_invoice("test")
    settings.cache_clear()
  asyncio.run(run())


def test_create_invoice_rejects_untrusted_checkout_and_non_success(monkeypatch):
  async def run():
    _configure(monkeypatch)

    class FakeClient:
        def __init__(self, timeout): pass
        async def __aenter__(self): return self
        async def __aexit__(self, *_args): return None
        async def post(self, *_args, **_kwargs):
            return httpx.Response(200, json={"response_code": "00",
                "response_text": "https://attacker.example/steal", "token": "test"})

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    with pytest.raises(PayDunyaError):
        await create_invoice(reference="GLUCK-1", workspace_id="w", plan_code="basic",
            months=1, amount=3000, description="Abonnement")
    settings.cache_clear()
  asyncio.run(run())


def test_confirm_invoice_uses_provider_status_endpoint_and_checks_hash(monkeypatch):
  async def run():
    _configure(monkeypatch)
    expected_hash = hashlib.sha512(b"sandbox-master-secret").hexdigest()
    captured = {}

    class FakeClient:
        def __init__(self, timeout): pass
        async def __aenter__(self): return self
        async def __aexit__(self, *_args): return None
        async def get(self, url, headers):
            captured.update(url=url, headers=headers)
            return httpx.Response(200, json={"response_code": "00", "hash": expected_hash,
                "status": "pending", "invoice": {"token": "test", "total_amount": 3000}})

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    result = await confirm_invoice("test")
    assert captured["url"] == f"{SANDBOX_API}/checkout-invoice/confirm/test"
    assert result["status"] == "pending"
    settings.cache_clear()
  asyncio.run(run())


def test_confirm_invoice_rejects_explicit_non_xof_currency(monkeypatch):
  async def run():
    _configure(monkeypatch)
    expected_hash = hashlib.sha512(b"sandbox-master-secret").hexdigest()

    class FakeClient:
        def __init__(self, timeout): pass
        async def __aenter__(self): return self
        async def __aexit__(self, *_args): return None
        async def get(self, _url, headers):
            assert headers["PAYDUNYA-MASTER-KEY"] == "sandbox-master-secret"
            return httpx.Response(200, json={"response_code": "00", "hash": expected_hash,
                "status": "completed", "invoice": {
                    "token": "test", "total_amount": 3000, "currency": "USD"}})

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    with pytest.raises(PayDunyaError, match="devise"):
        await confirm_invoice("test")
    settings.cache_clear()
  asyncio.run(run())

@pytest.mark.parametrize(("months", "expected_amount"), [(1, 3000), (12, 30000)])
def test_paydunya_payment_intent_is_workspace_scoped_and_reuses_pending_invoice(
        client, database, monkeypatch, months, expected_amount):
    _configure(monkeypatch)
    calls = []

    async def fake_create_invoice(**kwargs):
        calls.append(kwargs)
        return {"token": "test",
            "checkout_url": "https://app.paydunya.com/sandbox-checkout/invoice/test"}

    monkeypatch.setattr("app.payment_routes.create_invoice", fake_create_invoice)
    request = {"plan_code": "basic", "months": months}
    first = client.post("/api/v1/subscription/payment-intents", json=request)
    second = client.post("/api/v1/subscription/payment-intents", json=request)
    assert first.status_code == 200, first.text
    assert second.status_code == 200, second.text
    assert second.json()["reused"] is True
    assert len(calls) == 1
    assert calls[0]["months"] == months
    assert calls[0]["amount"] == expected_amount
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == first.json()["reference"]))
    assert payment.payment_method == "paydunya"
    assert payment.workspace_id is not None
    assert payment.created_by == client.current_user.id
    assert payment.provider_payment_id == "test"
    assert payment.amount == expected_amount
    assert payment.months == months
    db.close()
    settings.cache_clear()


def test_disabled_paydunya_provider_blocks_new_invoice_without_external_call(
        client, database, monkeypatch):
    _configure(monkeypatch)
    db = database()
    db.add(PaymentProviderSetting(id=1, provider="paydunya", enabled=False))
    db.commit()
    db.close()
    calls = []

    async def fake_create_invoice(**kwargs):
        calls.append(kwargs)
        raise AssertionError("Le fournisseur doit rester inactif")

    monkeypatch.setattr("app.payment_routes.create_invoice", fake_create_invoice)
    response = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 1})
    assert response.status_code == 503
    assert response.json()["detail"]["code"] == "payment_provider_disabled"
    assert calls == []
    db = database()
    assert db.query(SubscriptionPayment).count() == 0
    db.close()
    settings.cache_clear()


def test_non_manager_workspace_member_cannot_start_paydunya_payment(
        client, database, monkeypatch):
    _configure(monkeypatch)
    owner = Profile(id=uuid.uuid4(), full_name="Owner")
    db = database()
    db.add(owner)
    db.commit()
    workspace = ensure_personal_workspace(owner.id, "Autre entreprise", db)
    workspace_id = workspace.id
    db.add(WorkspaceMember(workspace_id=workspace.id, user_id=client.current_user.id,
        role="viewer", status="active", invited_by=owner.id))
    db.commit()
    db.close()
    response = client.post("/api/v1/subscription/payment-intents",
        headers={"X-Workspace-ID": str(workspace_id)},
        json={"plan_code": "basic", "months": 1})
    assert response.status_code == 403
    settings.cache_clear()


@pytest.mark.parametrize(("months", "expected_amount"), [(1, 3000), (12, 30000)])
def test_paydunya_server_confirmation_activates_workspace_once_and_checks_amount(
        client, database, monkeypatch, months, expected_amount):
    _configure(monkeypatch)
    db = database()
    owner = client.current_user
    workspace = ensure_personal_workspace(owner.id, "GLUCK Test", db)
    db.add(_plan_row())
    reference = f"GLUCK-{uuid.uuid4()}"
    payment = SubscriptionPayment(user_id=owner.id, created_by=owner.id,
        workspace_id=workspace.id, amount=expected_amount, payment_method="paydunya",
        reference=reference, plan_code="basic", months=months, provider_payment_id="test",
        plan_snapshot={"code": "basic", "features": {}}, status=PaymentStatus.pending)
    db.add(payment)
    db.commit()
    workspace_id = workspace.id
    db.close()

    async def fake_confirm(_token):
        return {"response_code": "00", "status": "completed",
            "invoice": {"token": "test", "total_amount": expected_amount},
            "custom_data": {"gluck_reference": reference,
                "gluck_workspace_id": str(workspace_id),
                "gluck_plan_code": "basic", "gluck_months": months,
                "gluck_currency": "XOF"}}

    monkeypatch.setattr("app.payment_routes.confirm_invoice", fake_confirm)
    response = client.post(f"/api/v1/subscription/payments/{reference}/verify",
        headers={"X-Workspace-ID": str(workspace_id)})
    duplicate = client.post(f"/api/v1/subscription/payments/{reference}/verify",
        headers={"X-Workspace-ID": str(workspace_id)})
    assert response.status_code == 200, response.text
    assert response.json()["status"] == "completed"
    assert duplicate.status_code == 200 and duplicate.json()["duplicate"] is True
    db = database()
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.workspace_id == workspace_id)) == 1
    persisted = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == reference))
    assert persisted.status is PaymentStatus.verified
    subscription = db.scalar(select(Subscription).where(
        Subscription.workspace_id == workspace_id))
    assert subscription is not None and subscription.expires_at > subscription.started_at
    if months == 12:
        assert subscription.expires_at - subscription.started_at > timedelta(days=360)
    db.close()
    settings.cache_clear()


def test_paydunya_ipn_rejects_bad_hash_and_confirmed_amount_mismatch(
        client, database, monkeypatch):
    _configure(monkeypatch)
    db = database()
    owner = client.current_user
    workspace = ensure_personal_workspace(owner.id, "GLUCK Test", db)
    workspace_id = workspace.id
    reference = f"GLUCK-{uuid.uuid4()}"
    db.add(_plan_row())
    db.add(SubscriptionPayment(user_id=owner.id, created_by=owner.id,
        workspace_id=workspace_id, amount=3000, payment_method="paydunya",
        reference=reference, plan_code="basic", months=1, provider_payment_id="test",
        plan_snapshot={"code": "basic", "features": {}}, status=PaymentStatus.pending))
    db.commit()
    db.close()
    data = {"hash": "bad", "status": "completed", "invoice": {"token": "test"},
        "custom_data": {"gluck_reference": reference}}
    bad = client.post("/api/v1/webhooks/paydunya", data={"data": json.dumps(data)})
    assert bad.status_code == 401
    db = database()
    assert db.scalar(select(func.count()).select_from(AdminAuditLog).where(
        AdminAuditLog.action == "payment.paydunya_ipn_received")) == 0
    db.close()

    good_hash = hashlib.sha512(b"sandbox-master-secret").hexdigest()
    data["hash"] = good_hash
    encoded = urlencode({"data": json.dumps(data)})

    async def wrong_amount(_token):
        return {"response_code": "00", "status": "completed",
            "invoice": {"token": "test", "total_amount": 2900},
            "custom_data": {"gluck_reference": reference,
                "gluck_workspace_id": str(workspace_id),
                "gluck_plan_code": "basic", "gluck_months": 1,
                "gluck_currency": "XOF"}}

    monkeypatch.setattr("app.payment_routes.confirm_invoice", wrong_amount)
    mismatch = client.post("/api/v1/webhooks/paydunya", content=encoded,
        headers={"content-type": "application/x-www-form-urlencoded"})
    assert mismatch.status_code == 422
    db = database()
    persisted = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == reference))
    assert persisted.status is PaymentStatus.pending
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.workspace_id == workspace_id)) == 0
    ipn_event = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "payment.paydunya_ipn_received"))
    assert ipn_event is not None
    assert ipn_event.target_id == str(persisted.id)
    assert ipn_event.new_value == {"notification_status": "completed"}
    db.close()
    settings.cache_clear()


def test_authenticated_repeated_paydunya_ipn_is_audited_but_activates_once(
        client, database, monkeypatch):
    _configure(monkeypatch)
    db = database()
    owner = client.current_user
    workspace = ensure_personal_workspace(owner.id, "GLUCK Test", db)
    workspace_id = workspace.id
    reference = f"GLUCK-{uuid.uuid4()}"
    db.add(_plan_row())
    payment = SubscriptionPayment(user_id=owner.id, created_by=owner.id,
        workspace_id=workspace_id, amount=3000, payment_method="paydunya",
        reference=reference, plan_code="basic", months=1, provider_payment_id="test",
        plan_snapshot={"code": "basic", "features": {}}, status=PaymentStatus.pending)
    db.add(payment)
    db.commit()
    db.close()

    async def completed(_token):
        return {"response_code": "00", "status": "completed",
            "invoice": {"token": "test", "total_amount": 3000},
            "custom_data": {"gluck_reference": reference,
                "gluck_workspace_id": str(workspace_id), "gluck_plan_code": "basic",
                "gluck_months": 1, "gluck_currency": "XOF"}}

    monkeypatch.setattr("app.payment_routes.confirm_invoice", completed)
    signed_data = {"hash": hashlib.sha512(b"sandbox-master-secret").hexdigest(),
        "status": "completed", "invoice": {"token": "test"},
        "custom_data": {"gluck_reference": reference}}
    encoded = urlencode({"data": json.dumps(signed_data)})
    headers = {"content-type": "application/x-www-form-urlencoded"}

    first = client.post("/api/v1/webhooks/paydunya", content=encoded, headers=headers)
    second = client.post("/api/v1/webhooks/paydunya", content=encoded, headers=headers)
    assert first.status_code == 200 and first.json()["processed"] is True
    assert second.status_code == 200 and second.json()["duplicate"] is True

    db = database()
    assert db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.workspace_id == workspace_id)) == 1
    assert db.scalar(select(func.count()).select_from(AdminAuditLog).where(
        AdminAuditLog.action == "payment.paydunya_ipn_received")) == 2
    assert db.scalar(select(func.count()).select_from(AdminAuditLog).where(
        AdminAuditLog.action == "payment.paydunya_verified")) == 1
    db.close()
    settings.cache_clear()
