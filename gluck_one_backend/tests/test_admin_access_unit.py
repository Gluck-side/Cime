import uuid
from types import SimpleNamespace

import httpx
import pytest
from fastapi import HTTPException
from pydantic import SecretStr
from sqlalchemy import select

import app.admin as admin_routes
from app.models import AdminAuditLog, AdminPermissionGrant, PlatformSetting, Profile, Role
from app.schemas import AdminAccessUpdate, AdminActionJustification, CancellationWindowUpdate


def test_super_admin_authority_is_bound_to_configured_owner_user_id(monkeypatch):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Owner")
    other_super_admin = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Other")
    monkeypatch.setattr(admin_routes, "settings", lambda: SimpleNamespace(
        super_admin_owner_user_id=owner.id,
    ))

    assert admin_routes.require_super_admin(owner) is owner
    with pytest.raises(HTTPException) as denied_super_admin:
        admin_routes.require_super_admin(other_super_admin)
    assert denied_super_admin.value.status_code == 403
    assert denied_super_admin.value.detail["code"] == "super_admin_owner_only"

    with pytest.raises(HTTPException) as denied_admin_route:
        admin_routes.require_admin(other_super_admin)
    assert denied_admin_route.value.status_code == 403

    with pytest.raises(HTTPException) as denied_permission_bypass:
        admin_routes.require_admin_permission("users.read")(other_super_admin)
    assert denied_permission_bypass.value.status_code == 403


def test_admin_access_grant_and_revoke_are_recorded_without_http_testclient(database):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Owner")
    target = Profile(id=uuid.uuid4(), role=Role.merchant, full_name="Support")
    db = database()
    db.add_all([owner, target])
    db.commit()

    promoted = admin_routes.update_delegated_admin_access(target.id,
        AdminAccessUpdate(role="admin", permissions=["users.read", "users.auth_support"],
            justification="Assistance aux comptes clients"), owner, db)
    assert promoted == {"id": str(target.id), "role": "admin",
        "permissions": ["users.auth_support", "users.read"]}
    grants = db.scalars(select(AdminPermissionGrant).where(
        AdminPermissionGrant.user_id == target.id)).all()
    assert {grant.permission_key for grant in grants} == {"users.read", "users.auth_support"}
    assert all(grant.granted_by == owner.id for grant in grants)

    admin_routes.require_admin_permission("users.read")(target, db)
    with pytest.raises(HTTPException) as denied:
        admin_routes.require_admin_permission("payments.read")(target, db)
    assert denied.value.status_code == 403

    admin_routes.update_delegated_admin_access(target.id,
        AdminAccessUpdate(role="merchant", permissions=[], justification="Fin de mission"), owner, db)
    assert db.get(Profile, target.id).role is Role.merchant
    assert db.scalars(select(AdminPermissionGrant).where(
        AdminPermissionGrant.user_id == target.id)).all() == []
    entries = db.scalars(select(AdminAuditLog).where(
        AdminAuditLog.action == "admin.access.updated")).all()
    assert len(entries) == 2
    assert {entry.justification for entry in entries} == {
        "Assistance aux comptes clients", "Fin de mission"}
    assert {str(entry.new_value["role"]) for entry in entries} == {"admin", "merchant"}
    db.close()


def test_delegated_admin_cannot_change_super_admin_or_grant_unknown_permission(database):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin)
    target = Profile(id=uuid.uuid4(), role=Role.merchant)
    other_owner = Profile(id=uuid.uuid4(), role=Role.super_admin)
    db = database()
    db.add_all([owner, target, other_owner])
    db.commit()

    with pytest.raises(HTTPException) as own:
        admin_routes.update_delegated_admin_access(owner.id,
            AdminAccessUpdate(role="merchant", permissions=[], justification="Refus changement"), owner, db)
    assert own.value.status_code == 409
    with pytest.raises(HTTPException) as protected:
        admin_routes.update_delegated_admin_access(other_owner.id,
            AdminAccessUpdate(role="admin", permissions=[], justification="Refus changement"), owner, db)
    assert protected.value.status_code == 409
    with pytest.raises(HTTPException) as invalid:
        admin_routes.update_delegated_admin_access(target.id,
            AdminAccessUpdate(role="admin", permissions=["root.all"], justification="Droit inconnu"), owner, db)
    assert invalid.value.status_code == 422
    assert db.get(Profile, target.id).role is Role.merchant
    db.close()


def test_super_admin_can_configure_audited_cancellation_window(database):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin)
    db = database()
    db.add(owner)
    db.commit()

    current = admin_routes.admin_activity_settings(owner, db)
    assert current["cancellation_window_hours"] == 10
    updated = admin_routes.update_admin_activity_settings(
        CancellationWindowUpdate(hours=6, justification="Fenêtre adaptée aux retours"),
        owner, db)
    assert updated["cancellation_window_hours"] == 6
    setting = db.get(PlatformSetting, "operation_cancellation_window_hours")
    assert setting.value == "6"
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "platform.cancellation_window.updated"))
    assert audit.justification == "Fenêtre adaptée aux retours"
    assert audit.new_value == {"hours": 6}
    db.close()


def test_super_admin_account_recovery_uses_one_time_password_minimum_length(
    database, monkeypatch,
):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Owner")
    target = Profile(id=uuid.uuid4(), role=Role.merchant, full_name="Merchant")
    db = database()
    db.add_all([owner, target])
    db.commit()
    monkeypatch.setattr(admin_routes, "settings", lambda: SimpleNamespace(
        supabase_url="https://staging-example.supabase.co",
        supabase_service_role_key=SecretStr("test-only-service-role-key"),
    ))
    requests = []

    def mock_update(url, *, headers, json, timeout):
        requests.append((url, headers, json, timeout))
        return httpx.Response(200, request=httpx.Request("PUT", url))

    monkeypatch.setattr(admin_routes.httpx, "put", mock_update)
    response = admin_routes.reset_pin(target.id,
        AdminActionJustification(justification="Compte bloqué après connexion"),
        owner, db)

    temporary_password = response["temporary_password"]
    assert len(temporary_password) >= 8
    assert response["must_change_pin"] is True
    assert requests[0][2] == {"password": temporary_password}
    assert requests[0][0].endswith(f"/auth/v1/admin/users/{target.id}")
    assert db.get(Profile, target.id).must_change_pin is True
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "auth.pin_reset"))
    assert audit is not None
    assert temporary_password not in audit.justification
    assert temporary_password not in str(audit.new_value)
    db.close()

