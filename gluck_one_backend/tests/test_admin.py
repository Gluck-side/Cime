import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import func, select

import app.admin as admin_routes
from app.auth import current_profile
from app.config import settings
from app.models import (AdminAuditLog, AdminPermissionGrant, PaymentStatus, Profile, Role, Subscription,
                        PaymentProviderSetting, SubscriptionPayment, SubscriptionStatus)


def _admin_and_customer(client, database):
    admin = client.current_user
    admin.role = Role.admin
    customer = Profile(id=uuid.uuid4(), phone_number="+22670000001", full_name="Client test")
    db = database()
    stored_admin = db.get(Profile, admin.id)
    assert stored_admin is not None
    stored_admin.role = Role.admin
    db.add(customer)
    db.add_all(AdminPermissionGrant(user_id=admin.id, permission_key=key,
        granted_by=admin.id) for key in admin_routes.ADMIN_PERMISSION_REGISTRY)
    db.commit()
    db.close()
    return admin, customer


def _enable_basic_multi_workspace(client, database):
    user = client.app.dependency_overrides[current_profile]()
    personal = next(row for row in client.get("/api/v1/workspaces").json()
                    if row["type"] == "personal")
    db = database()
    workspace_id = uuid.UUID(personal["id"])
    if db.query(Subscription).filter_by(workspace_id=workspace_id).first() is None:
        db.add(Subscription(user_id=user.id, workspace_id=workspace_id,
            plan_code="basic", status=SubscriptionStatus.active,
            started_at=datetime.now(timezone.utc)-timedelta(days=1),
            expires_at=datetime.now(timezone.utc)+timedelta(days=30), grace_days=0))
        db.commit()
    db.close()


def test_admin_workspace_supervision_is_role_protected(client, database):
    assert client.get("/api/v1/admin/workspaces").status_code == 403
    _admin_and_customer(client, database)
    _enable_basic_multi_workspace(client, database)
    created = client.post("/api/v1/workspaces", json={"name": "Espace supervisé"})
    assert created.status_code == 201
    response = client.get("/api/v1/admin/workspaces")
    assert response.status_code == 200, response.text
    row = next(item for item in response.json() if item["id"] == created.json()["id"])
    assert row["active_members"] == 1
    assert row["pending_invitations"] == 0
    assert row["max_members"] is None
    assert row["owner_counts_toward_member_limit"] is None


def test_super_admin_can_update_plan_activate_customer_and_audit(client, database):
    admin, customer = _admin_and_customer(client, database)
    admin.role = Role.super_admin
    db = database()
    db.get(Profile, admin.id).role = Role.super_admin
    db.commit()
    db.close()
    response = client.put("/api/v1/admin/plans/basic", json={
        "label": "Basique", "monthly_price": 3000, "max_products": 25,
        "max_operations_month": 150, "max_open_credits": 15,
        "history_days": 3650, "voice_minutes": 60,
        "features": {"daily_summary": True}, "active": True,
    })
    assert response.status_code == 200
    assert response.json()["monthly_price"] == 3000

    activated = client.post("/api/v1/admin/subscriptions/activate", json={
        "user_id": str(customer.id), "plan_code": "basic", "months": 2,
        "payment_amount": 6000, "payment_method": "manual",
        "reference": "TEST-REFERENCE-001", "justification": "Paiement vérifié en test",
    })
    assert activated.status_code == 200
    db = database()
    subscription = db.scalar(select(Subscription).where(
        Subscription.user_id == customer.id, Subscription.workspace_id.is_not(None)))
    assert subscription is not None and subscription.status is SubscriptionStatus.active
    assert subscription.workspace_id is not None
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "TEST-REFERENCE-001"))
    assert payment is not None
    assert payment.subscription_id == subscription.id
    assert payment.workspace_id == subscription.workspace_id
    assert payment.plan_code == "basic" and payment.months == 2
    actions = db.scalar(select(func.count()).select_from(AdminAuditLog).where(
        AdminAuditLog.actor_id == admin.id))
    assert actions == 2
    db.close()

    client.app.dependency_overrides[current_profile] = lambda: customer
    state = client.get("/api/v1/subscription/me")
    assert state.status_code == 200
    assert state.json()["plan"]["code"] == "basic"


def test_global_member_quotas_require_plan_permission_and_super_admin_can_change_them(client, database):
    admin, _ = _admin_and_customer(client, database)
    db = database()
    db.query(AdminPermissionGrant).filter_by(
        user_id=admin.id, permission_key="plans.manage").delete()
    db.commit()
    db.close()
    plans = {row["code"]: row for row in client.get("/api/v1/admin/plans").json()}
    assert {code: plans[code]["max_members"] for code in ("basic", "standard", "complete")} == {
        "basic": 2, "standard": 5, "complete": 10}
    assert all(plans[code]["owner_counts_toward_member_limit"] is True
               for code in ("basic", "standard", "complete"))

    denied = client.put("/api/v1/admin/plans/basic", json={
        "label": "Basique", "monthly_price": 3000, "max_products": 25,
        "max_operations_month": 150, "max_open_credits": 15,
        "history_days": 3650, "voice_minutes": 60,
        "features": {"daily_summary": True}, "active": True,
        "max_members": 1, "owner_counts_toward_member_limit": True,
    })
    assert denied.status_code == 403

    denied_without_seat_fields = client.put("/api/v1/admin/plans/basic", json={
        "label": "Basique", "monthly_price": 3000, "max_products": 10,
        "max_operations_month": 50, "max_open_credits": 5,
        "history_days": 3650, "voice_minutes": 60,
        "features": {"daily_summary": False}, "active": True,
    })
    assert denied_without_seat_fields.status_code == 403
    assert client.post("/api/v1/admin/plans", json={
        "code": "admin-created", "label": "Offre admin", "monthly_price": 1000,
        "max_products": 1, "max_operations_month": 1, "max_open_credits": 1,
        "history_days": 1, "voice_minutes": 0, "features": {},
    }).status_code == 403

    admin.role = Role.super_admin
    db = database(); db.get(Profile, admin.id).role = Role.super_admin; db.commit(); db.close()
    saved = client.put("/api/v1/admin/plans/basic", json={
        "label": "Basique", "monthly_price": 3000, "max_products": 25,
        "max_operations_month": 150, "max_open_credits": 15,
        "history_days": 3650, "voice_minutes": 60,
        "features": {"daily_summary": True}, "active": True,
        "max_members": 1, "owner_counts_toward_member_limit": True,
    })
    assert saved.status_code == 200, saved.text
    assert saved.json()["max_members"] == 1

    entry = client.get("/api/v1/admin/audit-log").json()[0]
    assert entry["actor_id"] == str(admin.id)
    assert entry["action"] == "plan.member_quota.updated"
    assert entry["target_id"] == "basic"
    assert entry["old_value"]["max_members"] == 2
    assert entry["new_value"]["max_members"] == 1


def test_admin_can_read_payment_history_for_customer_only(client, database):
    _admin_and_customer(client, database)
    db = database()
    customer = db.scalar(select(Profile).where(Profile.phone_number == "+22670000001"))
    assert customer is not None
    now = datetime.now(timezone.utc)
    db.add_all([SubscriptionPayment(user_id=customer.id, amount=3000,
        payment_method="manual", reference=f"TEST-PAYMENT-{index:03d}",
        created_at=now-timedelta(days=index), status=PaymentStatus.pending)
        for index in range(1, 4)])
    db.commit()
    db.close()

    response = client.get("/api/v1/admin/payments")
    assert response.status_code == 200
    rows = response.json()
    assert len(rows) == 3
    assert rows[0]["reference"] == "TEST-PAYMENT-001"
    assert rows[0]["status"] == "pending"
    page_one = client.get("/api/v1/admin/payments?limit=2&offset=0")
    page_two = client.get("/api/v1/admin/payments?limit=2&offset=2")
    assert [row["reference"] for row in page_one.json()] == [
        "TEST-PAYMENT-001", "TEST-PAYMENT-002"]
    assert [row["reference"] for row in page_two.json()] == ["TEST-PAYMENT-003"]


def test_admin_health_checks_database_and_does_not_return_secrets(client):
    client.current_user.role = Role.super_admin
    response = client.get("/api/v1/admin/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "healthy"
    assert body["services"]["database"]["status"] == "healthy"
    assert body["version"] == "0.1.0"
    assert "secret" not in str(body).lower()


def test_integration_inventory_reports_configuration_without_secret_values(client, database):
    _admin_and_customer(client, database)
    response = client.get("/api/v1/admin/integrations")
    assert response.status_code == 200
    rows = {item["id"]: item for item in response.json()["services"]}
    assert rows["supabase_auth"]["status"] in ("configured", "not_configured")
    assert rows["auth_email"]["status"] == "manual_review_required"
    assert rows["auth_email"]["configured"] is False
    assert rows["auth_email"]["test_available"] is False
    assert rows["auth_whatsapp"]["status"] == "manual_review_required"
    assert rows["auth_whatsapp"]["configured"] is False
    assert rows["auth_whatsapp"]["test_available"] is False
    assert rows["postgres"]["status"] == "not_configured"
    assert rows["rls"]["status"] == "not_configured"
    assert rows["yengapay"]["status"] == "not_configured"
    assert rows["notifications"]["status"] == "not_implemented"
    assert rows["announcements"]["status"] == "not_implemented"
    assert rows["backups"]["status"] == "not_configured"
    assert response.json()["security_review"]["mfa_status"] == "manual_review_required"
    assert "secret" not in str(response.json()).lower()


def test_payment_provider_settings_are_super_admin_only_and_never_return_secrets(
        client, database, monkeypatch):
    admin, _ = _admin_and_customer(client, database)
    monkeypatch.setenv("PAYDUNYA_MASTER_KEY", "sandbox-master-test-only")
    monkeypatch.setenv("PAYDUNYA_PRIVATE_KEY", "sandbox-private-test-only")
    monkeypatch.setenv("PAYDUNYA_TOKEN", "sandbox-token-test-only")
    monkeypatch.setenv("APP_ENV", "development")
    monkeypatch.setenv("PAYDUNYA_MODE", "test")
    monkeypatch.setenv("PAYDUNYA_LIVE_ENABLED", "false")
    monkeypatch.setenv("PAYDUNYA_CURRENCY", "XOF")
    monkeypatch.setenv("PAYDUNYA_CALLBACK_URL", "https://payments.example.test/api/v1/webhooks/paydunya")
    monkeypatch.setenv("PAYDUNYA_RETURN_URL", "https://app.example.test/payment/return")
    monkeypatch.setenv("PAYDUNYA_CANCEL_URL", "https://app.example.test/payment/cancel")
    settings.cache_clear()
    try:
        before = client.get("/api/v1/admin/payment-provider")
        assert before.status_code == 200, before.text
        assert before.json()["provider"] == "paydunya"
        assert before.json()["active_provider"] == "paydunya"
        assert before.json()["enabled_for_new_payments"] is True
        assert before.json()["environment"] == "sandbox"
        assert before.json()["credentials_configured"] is True
        assert before.json()["connection_status"] == "not_checked"
        assert before.json()["live_mode_supported"] is True
        assert before.json()["live_mode_enabled"] is False
        assert before.json()["live_credentials_configured"] is False
        assert "PAYDUNYA_LIVE_ENABLED=true" in before.json()["live_mode_block_reason"]
        assert before.json()["callback_configuration"] == {
            "ipn_https_configured": True,
            "return_https_configured": True,
            "cancel_https_configured": True,
            "public_reachability_verified": False,
        }
        assert before.json()["payment_counts"] == {
            "total": 0, "pending": 0, "verified": 0, "rejected": 0}
        assert before.json()["last_checked_at"] is None
        assert "example.test" not in before.text
        assert "sandbox-master-test-only" not in before.text
        assert "sandbox-private-test-only" not in before.text
        assert "sandbox-token-test-only" not in before.text

        denied = client.put("/api/v1/admin/payment-provider", json={"enabled": False})
        assert denied.status_code == 403
        client.current_user.role = Role.super_admin
        db = database()
        db.get(Profile, admin.id).role = Role.super_admin
        db.commit()
        db.close()

        saved = client.put("/api/v1/admin/payment-provider", json={"enabled": False})
        assert saved.status_code == 200, saved.text
        assert saved.json()["enabled_for_new_payments"] is False
        assert saved.json()["active_provider"] is None
        assert saved.json()["legacy_providers"][0]["new_payments_enabled"] is False
        db = database()
        row = db.get(PaymentProviderSetting, 1)
        assert row is not None and row.provider == "paydunya" and row.enabled is False
        entry = db.scalar(select(AdminAuditLog).where(
            AdminAuditLog.action == "payment_provider.new_payments_toggled"))
        assert entry is not None and entry.actor_id == admin.id
        assert entry.old_value == {"enabled_for_new_payments": True}
        assert entry.new_value == {"enabled_for_new_payments": False, "environment": "sandbox"}
        db.close()

        for key in ("PAYDUNYA_MASTER_KEY", "PAYDUNYA_PRIVATE_KEY", "PAYDUNYA_TOKEN"):
            monkeypatch.delenv(key, raising=False)
        settings.cache_clear()
        cannot_enable = client.put("/api/v1/admin/payment-provider", json={"enabled": True})
        assert cannot_enable.status_code == 409
        assert cannot_enable.json()["detail"]["code"] == "payment_provider_not_configured"
        db = database()
        row = db.get(PaymentProviderSetting, 1)
        assert row is not None and row.enabled is False
        db.close()
    finally:
        settings.cache_clear()


def test_live_requires_a_new_live_environment_toggle_even_if_sandbox_was_enabled(
        client, database, monkeypatch):
    admin, _ = _admin_and_customer(client, database)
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
    monkeypatch.setenv("PAYDUNYA_MASTER_KEY", "live-master-test-only")
    monkeypatch.setenv("PAYDUNYA_PRIVATE_KEY", "live-private-test-only")
    monkeypatch.setenv("PAYDUNYA_TOKEN", "live-token-test-only")
    monkeypatch.setenv("PAYDUNYA_CALLBACK_URL", "https://api.example.com/api/v1/webhooks/paydunya")
    settings.cache_clear()
    try:
        db = database()
        db.add(PaymentProviderSetting(id=1, provider="paydunya", enabled=True))
        db.add(AdminAuditLog(actor_id=admin.id,
            action="payment_provider.new_payments_toggled", target_id="paydunya",
            justification="Activation Sandbox historique.",
            old_value={"enabled_for_new_payments": False},
            new_value={"enabled_for_new_payments": True, "environment": "sandbox"},
            created_at=datetime.now(timezone.utc) - timedelta(seconds=10)))
        db.commit()
        db.close()

        before = client.get("/api/v1/admin/payment-provider")
        assert before.status_code == 200, before.text
        assert before.json()["environment"] == "live"
        assert before.json()["credentials_configured"] is True
        assert before.json()["live_credentials_configured"] is True
        assert before.json()["enabled_for_new_payments"] is False
        assert before.json()["live_mode_enabled"] is False
        assert "live-master-test-only" not in before.text

        client.current_user.role = Role.super_admin
        db = database()
        db.get(Profile, admin.id).role = Role.super_admin
        db.commit()
        db.close()
        activated = client.put("/api/v1/admin/payment-provider", json={"enabled": True})
        assert activated.status_code == 200, activated.text
        assert activated.json()["enabled_for_new_payments"] is True
        assert activated.json()["live_mode_enabled"] is True
        db = database()
        last_toggle = db.scalar(select(AdminAuditLog).where(
            AdminAuditLog.action == "payment_provider.new_payments_toggled"
        ).order_by(AdminAuditLog.created_at.desc()).limit(1))
        assert last_toggle is not None
        assert last_toggle.new_value == {
            "enabled_for_new_payments": True, "environment": "live"}
        db.close()
    finally:
        settings.cache_clear()


def test_ordinary_user_cannot_use_admin_supervision_routes(client):
    for path in ("/api/v1/admin/health", "/api/v1/admin/integrations",
                 "/api/v1/admin/subscriptions", "/api/v1/admin/audit-log",
                 "/api/v1/admin/payments",
                 f"/api/v1/admin/payments/{uuid.uuid4()}"):
        response = client.get(path)
        assert response.status_code == 403, path
    response = client.post("/api/v1/admin/integrations/supabase/check")
    assert response.status_code == 403
    assert client.get("/api/v1/admin/feature-registry").status_code == 403
    plan_payload = {
        "code": "ordinary_plan", "label": "Plan test", "monthly_price": 1000,
        "max_products": 1, "max_operations_month": 1, "max_open_credits": 1,
        "history_days": 1, "voice_minutes": 0, "features": {},
    }
    assert client.post("/api/v1/admin/plans", json=plan_payload).status_code == 403
    assert client.put("/api/v1/admin/plans/basic", json={
        **plan_payload, "label": "Basique", "billing_period": "monthly",
        "period_months": 1,
    }).status_code == 403
    payment_id = uuid.uuid4()
    body = {"justification": "test d’accès administrateur refusé"}
    assert client.post(f"/api/v1/admin/payments/{payment_id}/approve", json=body).status_code == 403
    assert client.post(f"/api/v1/admin/payments/{payment_id}/reject", json=body).status_code == 403


def test_super_admin_can_promote_and_delegate_then_revoke_admin_access(client, database):
    owner = client.current_user
    owner.role = Role.super_admin
    merchant = Profile(id=uuid.uuid4(), phone_number="+22670000002", full_name="Nouveau membre")
    db = database()
    db.get(Profile, owner.id).role = Role.super_admin
    db.add(merchant)
    db.commit()
    db.close()

    permissions = client.get("/api/v1/admin/permissions")
    assert permissions.status_code == 200
    assert "users.read" in {row["key"] for row in permissions.json()}
    payload = {"role": "admin", "permissions": ["users.read"],
        "justification": "Intégration du support client"}
    promoted = client.put(f"/api/v1/admin/users/{merchant.id}/admin-access", json=payload)
    assert promoted.status_code == 200, promoted.text
    assert promoted.json()["permissions"] == ["users.read"]
    listed = client.get("/api/v1/admin/administrators")
    assert listed.status_code == 200
    assert next(row for row in listed.json() if row["id"] == str(merchant.id))["permissions"] == ["users.read"]

    client.app.dependency_overrides[current_profile] = lambda: merchant
    merchant.role = Role.admin
    assert client.get("/api/v1/admin/access/me").json()["permissions"] == ["users.read"]
    assert client.get("/api/v1/admin/users").status_code == 200
    assert client.get("/api/v1/admin/payments").status_code == 403

    client.app.dependency_overrides[current_profile] = lambda: owner
    revoked = client.put(f"/api/v1/admin/users/{merchant.id}/admin-access", json={
        "role": "merchant", "permissions": [],
        "justification": "Fin de la mission d’assistance"})
    assert revoked.status_code == 200, revoked.text
    db = database()
    saved = db.get(Profile, merchant.id)
    grants = db.query(AdminPermissionGrant).filter_by(user_id=merchant.id).all()
    audits = db.query(AdminAuditLog).filter_by(action="admin.access.updated").order_by(
        AdminAuditLog.created_at.asc()).all()
    assert saved.role is Role.merchant and grants == [] and len(audits) == 2
    assert audits[-1].old_value == {"role": "admin", "permissions": ["users.read"]}
    assert audits[-1].new_value == {"role": "merchant", "permissions": []}
    db.close()


def test_delegated_admin_cannot_grant_or_modify_administrator_roles(client, database):
    admin, customer = _admin_and_customer(client, database)
    response = client.put(f"/api/v1/admin/users/{customer.id}/admin-access", json={
        "role": "admin", "permissions": ["users.read"],
        "justification": "Tentative de délégation"})
    assert response.status_code == 403
    assert response.json()["detail"]["code"] == "super_admin_required"


def test_super_admin_cannot_change_own_admin_access_or_delegate_unknown_permissions(client, database):
    owner = client.current_user
    owner.role = Role.super_admin
    db = database(); db.get(Profile, owner.id).role = Role.super_admin; db.commit(); db.close()
    own = client.put(f"/api/v1/admin/users/{owner.id}/admin-access", json={
        "role": "merchant", "permissions": [], "justification": "Changement demandé"})
    assert own.status_code == 409
    merchant = Profile(id=uuid.uuid4(), phone_number="+22670000003")
    db = database(); db.add(merchant); db.commit(); db.close()
    unknown = client.put(f"/api/v1/admin/users/{merchant.id}/admin-access", json={
        "role": "admin", "permissions": ["root.all"], "justification": "Droit inconnu"})
    assert unknown.status_code == 422
    db = database(); assert db.get(Profile, merchant.id).role is Role.merchant; db.close()


def test_admin_payment_search_filters_and_detail_use_persisted_records(client, database):
    admin, customer = _admin_and_customer(client, database)
    db = database()
    paydunya = SubscriptionPayment(user_id=customer.id, amount=3000,
        payment_method="paydunya", reference="GLUCK-PAY-ALPHA", months=1,
        provider_payment_id="invoice-token-test", status=PaymentStatus.pending)
    yenga = SubscriptionPayment(user_id=customer.id, amount=2500,
        payment_method="yengapay", reference="YENGA-PAY-BETA", months=1,
        status=PaymentStatus.rejected)
    db.add_all([paydunya, yenga])
    db.flush()
    db.add(AdminAuditLog(actor_id=admin.id, action="payment.test_event",
        target_id=str(paydunya.id), justification="Événement de test."))
    paydunya_id = paydunya.id
    db.commit()
    db.close()

    response = client.get("/api/v1/admin/payments?status=pending&payment_method=paydunya&reference=ALPHA")
    assert response.status_code == 200, response.text
    assert len(response.json()) == 1
    assert response.json()[0]["reference"] == "GLUCK-PAY-ALPHA"
    assert response.json()[0]["workspace_id"] is None
    assert "provider_transaction_id" not in response.json()[0]
    assert client.get("/api/v1/admin/payments?payment_method=unknown").json() == []

    detail = client.get(f"/api/v1/admin/payments/{paydunya_id}")
    assert detail.status_code == 200, detail.text
    assert detail.json()["provider_transaction_id"] == "invoice-token-test"
    assert detail.json()["ipn_event_history_complete"] is False
    assert detail.json()["audit_events"][0]["action"] == "payment.test_event"
    assert "checkout_url" not in detail.json()


def test_admin_can_read_subscription_list_and_audit_log(client, database):
    admin, customer = _admin_and_customer(client, database)
    db = database()
    subscription = Subscription(user_id=customer.id, plan_code="basic",
        status=SubscriptionStatus.active, started_at=datetime.now(timezone.utc),
        expires_at=datetime.now(timezone.utc))
    db.add(subscription)
    db.add(AdminAuditLog(actor_id=admin.id, action="test.action", target_id=str(customer.id),
        justification="test only"))
    db.commit()
    db.close()
    subscriptions = client.get("/api/v1/admin/subscriptions")
    audits = client.get("/api/v1/admin/audit-log")
    assert subscriptions.status_code == audits.status_code == 200
    assert subscriptions.json()[0]["user_id"] == str(customer.id)
    assert audits.json()[0]["action"] == "test.action"
    assert audits.json()[0]["actor_id"] == str(admin.id)


def test_supabase_auth_check_uses_public_jwks_and_persists_secret_free_history(client, database,
                                                                               monkeypatch):
    _admin_and_customer(client, database)
    monkeypatch.setenv("SUPABASE_URL", "https://project-ref.supabase.co")
    settings.cache_clear()
    calls = []

    class Response:
        status_code = 200

        @staticmethod
        def json():
            return {"keys": [{"kty": "RSA", "kid": "test-key-id"}]}

    class FakeClient:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def get(self, url, **kwargs):
            calls.append(url)
            return Response()

    monkeypatch.setattr(admin_routes.httpx, "AsyncClient", lambda **kwargs: FakeClient())
    try:
        response = client.post("/api/v1/admin/integrations/supabase_auth/check")
    finally:
        settings.cache_clear()
    assert response.status_code == 200
    assert response.json()["status"] == "connection_verified"
    assert calls == ["https://project-ref.supabase.co/auth/v1/.well-known/jwks.json"]
    assert "service_role" not in str(response.json()).lower()
    assert "keys" not in str(response.json()).lower()
    inventory = client.get("/api/v1/admin/integrations").json()
    auth = next(row for row in inventory["services"] if row["id"] == "supabase_auth")
    assert auth["status"] == "connection_verified"
    assert auth["last_check"]["message"] == response.json()["message"]
    assert len(auth["history"]) == 1


def test_postgres_and_rls_checks_are_distinct_and_log_limited_results(client, database):
    _admin_and_customer(client, database)
    postgres = client.post("/api/v1/admin/integrations/postgres/check")
    rls = client.post("/api/v1/admin/integrations/rls/check")
    assert postgres.status_code == rls.status_code == 200
    assert postgres.json()["status"] == "degraded"  # the test database is SQLite
    assert "PostgreSQL" in postgres.json()["message"]
    assert rls.json()["status"] == "degraded"
    assert "RLS indisponible" in rls.json()["message"]
    inventory = client.get("/api/v1/admin/integrations").json()
    rows = {row["id"]: row for row in inventory["services"]}
    assert rows["postgres"]["last_check"]["status"] == "degraded"
    assert rows["rls"]["last_check"]["status"] == "degraded"
    db = database()
    events = db.scalars(select(AdminAuditLog).where(
        AdminAuditLog.action == "integration.check")).all()
    assert {event.target_id for event in events} == {"postgres", "rls"}
    assert all("password" not in str(event.new_value).lower() for event in events)
    db.close()


def test_postgres_rls_inspection_marks_tables_without_policies_as_degraded(monkeypatch):
    import asyncio
    from types import SimpleNamespace

    monkeypatch.setattr(admin_routes, "settings", lambda: SimpleNamespace(app_env="staging"))
    names = {"profiles", "workspaces", "workspace_members", "products", "sales",
        "sale_items", "purchases", "purchase_items", "expenses", "subscriptions",
        "subscription_payments", "subscription_plans", "platform_settings",
        "admin_audit_log", "admin_permission_grants", "revoked_auth_sessions",
        "payment_provider_settings"}
    no_policy = {"admin_audit_log", "admin_permission_grants", "payment_provider_settings",
        "platform_settings", "revoked_auth_sessions", "subscription_plans"}

    class Result:
        def __init__(self, rows): self.rows = rows
        def mappings(self): return self
        def all(self): return self.rows

    class FakeDatabase:
        bind = SimpleNamespace(dialect=SimpleNamespace(name="postgresql"))
        def __init__(self): self.audit = None
        def execute(self, statement):
            sql = str(statement)
            if "FROM pg_tables" in sql:
                return Result([{"tablename": name, "rowsecurity": True} for name in sorted(names)])
            return Result([{"tablename": name, "policy_count": 0 if name in no_policy else 2}
                           for name in sorted(names)])
        def rollback(self): pass
        def add(self, audit): self.audit = audit
        def commit(self): pass

    admin = SimpleNamespace(id=uuid.uuid4())
    db = FakeDatabase()
    result = asyncio.run(admin_routes.check_integration("rls", admin, db))
    assert result["status"] == "degraded"
    assert "RLS activé sur 17/17" in result["message"]
    assert "sans politique explicite : 6" in result["message"]
    assert "admin_audit_log" in result["message"]
    assert db.audit.new_value["status"] == "degraded"
    assert "pg_policies" not in result["message"]


def test_paydunya_connection_probe_is_sandbox_read_only_and_never_creates_invoice(
        client, database, monkeypatch):
    _admin_and_customer(client, database)
    monkeypatch.setenv("APP_ENV", "development")
    monkeypatch.setenv("PAYDUNYA_MODE", "test")
    monkeypatch.setenv("PAYDUNYA_CURRENCY", "XOF")
    monkeypatch.setenv("PAYDUNYA_MASTER_KEY", "sandbox-master-secret")
    monkeypatch.setenv("PAYDUNYA_PRIVATE_KEY", "sandbox-private-secret")
    monkeypatch.setenv("PAYDUNYA_TOKEN", "sandbox-token-secret")
    settings.cache_clear()
    calls = []

    class Response:
        status_code = 200

        @staticmethod
        def json():
            return {"response_code": "01", "response_text": "Synthetic invoice not found"}

    class FakeClient:
        async def __aenter__(self): return self
        async def __aexit__(self, *args): return None
        async def get(self, url, headers=None, **kwargs):
            calls.append((url, headers))
            return Response()
        async def post(self, *args, **kwargs):
            raise AssertionError("A connection check must never create an invoice")

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", lambda **kwargs: FakeClient())
    try:
        response = client.post("/api/v1/admin/integrations/paydunya/check")
    finally:
        settings.cache_clear()
    assert response.status_code == 200
    assert response.json()["status"] == "connection_verified"
    assert "aucune facture" in response.json()["message"]
    assert len(calls) == 1
    url, headers = calls[0]
    assert url.startswith("https://app.paydunya.com/sandbox-api/v1/checkout-invoice/confirm/test_")
    assert "sandbox-master-secret" not in response.text
    assert headers["PAYDUNYA-MASTER-KEY"] == "sandbox-master-secret"


def test_paydunya_probe_refuses_live_mode_without_provider_request(client, database, monkeypatch):
    _admin_and_customer(client, database)
    from types import SimpleNamespace
    monkeypatch.setattr(admin_routes, "settings", lambda: SimpleNamespace(
        app_env="staging", paydunya_mode="live"))
    called = False

    class FakeClient:
        def __init__(self, **kwargs):
            nonlocal called
            called = True

    monkeypatch.setattr("app.paydunya.httpx.AsyncClient", FakeClient)
    try:
        response = client.post("/api/v1/admin/integrations/paydunya/check")
    finally:
        settings.cache_clear()
    assert response.status_code == 200
    assert response.json()["status"] == "degraded"
    assert not called
    assert "seuls APP_ENV non-production et PayDunya Sandbox" in response.json()["message"]


def test_yengapay_connection_check_is_read_only_and_does_not_return_key(client, database,
                                                                        monkeypatch):
    _admin_and_customer(client, database)
    monkeypatch.setenv("YENGAPAY_API_KEY", "test-yenga-secret")
    monkeypatch.setenv("YENGAPAY_ORGANIZATION_ID", "group-test")
    monkeypatch.setenv("YENGAPAY_PROJECT_ID", "project-test")
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", "test-webhook-secret")
    settings.cache_clear()
    calls = []

    class Response:
        status_code = 200

    class FakeClient:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def get(self, url, headers=None, **kwargs):
            calls.append((url, headers))
            return Response()

    monkeypatch.setattr(admin_routes.httpx, "AsyncClient", lambda **kwargs: FakeClient())
    try:
        response = client.post("/api/v1/admin/integrations/yengapay/check")
    finally:
        settings.cache_clear()
    assert response.status_code == 200
    assert response.json()["status"] == "connection_verified"
    assert calls[0][0].endswith("/groups/group-test/project/current/project-test")
    assert calls[0][1]["x-api-key"] == "test-yenga-secret"
    assert "test-yenga-secret" not in response.text
    assert "test-webhook-secret" not in response.text


def test_yengapay_connection_failure_is_reported_without_provider_body(client, database,
                                                                      monkeypatch):
    _admin_and_customer(client, database)
    monkeypatch.setenv("YENGAPAY_API_KEY", "never-return-this-key")
    monkeypatch.setenv("YENGAPAY_ORGANIZATION_ID", "group-test")
    monkeypatch.setenv("YENGAPAY_PROJECT_ID", "project-test")
    settings.cache_clear()

    class Response:
        status_code = 401
        text = "provider body must not reach admin"

    class FakeClient:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def get(self, *args, **kwargs):
            return Response()

    monkeypatch.setattr(admin_routes.httpx, "AsyncClient", lambda **kwargs: FakeClient())
    try:
        response = client.post("/api/v1/admin/integrations/yengapay/check")
    finally:
        settings.cache_clear()
    assert response.status_code == 200
    assert response.json()["status"] == "unavailable"
    assert "never-return-this-key" not in response.text
    assert "provider body must not reach admin" not in response.text


def test_yengapay_check_refuses_non_https_or_untrusted_hosts(client, database, monkeypatch):
    _admin_and_customer(client, database)
    monkeypatch.setenv("YENGAPAY_API_KEY", "must-not-be-sent")
    monkeypatch.setenv("YENGAPAY_ORGANIZATION_ID", "group-test")
    monkeypatch.setenv("YENGAPAY_PROJECT_ID", "project-test")
    monkeypatch.setenv("YENGAPAY_BASE_URL", "http://attacker.example/api/v1")
    settings.cache_clear()
    called = False

    class FakeClient:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def get(self, *args, **kwargs):
            nonlocal called
            called = True
            raise AssertionError("Untrusted host must not be contacted")

    monkeypatch.setattr(admin_routes.httpx, "AsyncClient", lambda **kwargs: FakeClient())
    try:
        response = client.post("/api/v1/admin/integrations/yengapay/check")
    finally:
        settings.cache_clear()
    assert response.status_code == 200
    assert response.json()["status"] == "degraded"
    assert not called
    assert "must-not-be-sent" not in response.text


def test_yengapay_sandbox_check_never_contacts_production_endpoint(client, database, monkeypatch):
    _admin_and_customer(client, database)
    monkeypatch.setenv("APP_ENV", "staging")
    monkeypatch.setenv("YENGAPAY_API_KEY", "historical-test-key")
    monkeypatch.setenv("YENGAPAY_ORGANIZATION_ID", "group-test")
    monkeypatch.setenv("YENGAPAY_PROJECT_ID", "project-test")
    monkeypatch.setenv("YENGAPAY_WEBHOOK_SECRET", "webhook-test-secret")
    monkeypatch.setenv("YENGAPAY_BASE_URL", "https://api.yengapay.com/api/v1")
    monkeypatch.setenv("SUPABASE_JWT_MODE", "jwks")
    monkeypatch.setenv("SUPABASE_SESSION_VALIDATION", "supabase_db")
    monkeypatch.setenv("DATABASE_URL", "postgresql+psycopg://user:password@db.example/test")
    settings.cache_clear()
    called = False

    class FakeClient:
        def __init__(self, **kwargs):
            nonlocal called
            called = True

    monkeypatch.setattr(admin_routes.httpx, "AsyncClient", FakeClient)
    try:
        response = client.post("/api/v1/admin/integrations/yengapay/check")
    finally:
        settings.cache_clear()
    assert response.status_code == 200
    assert response.json()["status"] == "degraded"
    assert not called
    assert "aucun appel Production" in response.json()["message"]
