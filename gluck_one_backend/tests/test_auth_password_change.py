from importlib import import_module
from types import SimpleNamespace

import httpx
from pydantic import SecretStr
from sqlalchemy import select

from app.auth import authenticated_profile, current_profile
from app.models import Profile


def _use_temporary_password_session(client, database):
    client.current_user.must_change_pin = True
    db = database()
    try:
        stored = db.get(Profile, client.current_user.id)
        assert stored is not None
        stored.must_change_pin = True
        db.commit()
    finally:
        db.close()
    client.app.dependency_overrides.pop(current_profile, None)
    client.app.dependency_overrides[authenticated_profile] = lambda: client.current_user


def test_temporary_password_blocks_protected_routes_but_allows_me(client, database):
    _use_temporary_password_session(client, database)

    profile = client.get("/api/v1/me")
    protected = client.get("/api/v1/workspaces")

    assert profile.status_code == 200
    assert profile.json()["must_change_pin"] is True
    assert protected.status_code == 403
    assert protected.json()["detail"]["code"] == "password_change_required"


def test_temporary_password_is_changed_through_supabase_admin_and_unblocks_account(
    client, database, monkeypatch,
):
    _use_temporary_password_session(client, database)
    routers = import_module("app.routers")
    monkeypatch.setattr(routers, "settings", lambda: SimpleNamespace(
        supabase_url="https://staging-example.supabase.co",
        supabase_service_role_key=SecretStr("test-only-service-role-key"),
    ))
    calls = []

    def update_user(url, *, headers, json, timeout):
        calls.append((url, headers, json, timeout))
        return httpx.Response(200, request=httpx.Request("PUT", url))

    monkeypatch.setattr(routers.httpx, "put", update_user)
    response = client.post("/api/v1/me/change-password", json={
        "new_password": "a-new-password-for-the-test",
    })

    assert response.status_code == 200
    assert response.json() == {"status": "updated", "must_change_pin": False}
    assert calls[0][0].endswith(f"/auth/v1/admin/users/{client.current_user.id}")
    assert calls[0][2] == {"password": "a-new-password-for-the-test"}
    assert calls[0][3] == 10
    db = database()
    try:
        stored = db.scalar(select(Profile).where(Profile.id == client.current_user.id))
        assert stored is not None and stored.must_change_pin is False
    finally:
        db.close()


def test_temporary_password_flag_stays_set_when_supabase_rejects_change(
    client, database, monkeypatch,
):
    _use_temporary_password_session(client, database)
    routers = import_module("app.routers")
    monkeypatch.setattr(routers, "settings", lambda: SimpleNamespace(
        supabase_url="https://staging-example.supabase.co",
        supabase_service_role_key=SecretStr("test-only-service-role-key"),
    ))

    def reject_update(url, **_kwargs):
        return httpx.Response(500, request=httpx.Request("PUT", url))

    monkeypatch.setattr(routers.httpx, "put", reject_update)
    response = client.post("/api/v1/me/change-password", json={
        "new_password": "a-new-password-for-the-test",
    })

    assert response.status_code == 502
    assert response.json()["detail"]["code"] == "auth_admin_failed"
    db = database()
    try:
        stored = db.scalar(select(Profile).where(Profile.id == client.current_user.id))
        assert stored is not None and stored.must_change_pin is True
    finally:
        db.close()


def test_password_change_requires_flag_and_eight_characters(client, database):
    _use_temporary_password_session(client, database)
    response = client.post("/api/v1/me/change-password", json={
        "new_password": "short",
    })
    assert response.status_code == 422


def test_password_change_is_rejected_when_no_temporary_password_is_pending(client):
    client.app.dependency_overrides.pop(current_profile, None)
    client.app.dependency_overrides[authenticated_profile] = lambda: client.current_user
    response = client.post("/api/v1/me/change-password", json={
        "new_password": "a-new-password-for-the-test",
    })
    assert response.status_code == 409
    assert response.json()["detail"]["code"] == "password_change_not_required"
