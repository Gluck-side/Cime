import base64
import json
import time
import uuid
from datetime import datetime, timezone

import jwt
import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials

from app.auth import authenticated_principal, authenticated_profile, verify_token
from app.config import settings

SECRET = "test-only-secret-key-with-32-bytes-or-more"
ISSUER = "https://test-project.supabase.co/auth/v1"


def token(**overrides):
    claims = {"sub": str(uuid.uuid4()), "session_id": str(uuid.uuid4()),
              "iss": ISSUER, "aud": "authenticated",
              "role": "authenticated", "exp": int(time.time()) + 120,
              "user_metadata": {"role": "admin"}}
    claims.update(overrides)
    return jwt.encode(claims, SECRET, algorithm="HS256")


def test_local_signature_verifies_and_returns_identity_only():
    settings.cache_clear()
    principal = verify_token(token())
    assert isinstance(principal.id, uuid.UUID)
    assert not hasattr(principal, "role")
    settings.cache_clear()


@pytest.mark.parametrize("claims,code", [
    ({"exp": int(time.time()) - 1}, "token_expired"),
    ({"iss": "https://other.supabase.co/auth/v1"}, "invalid_token"),
    ({"aud": "anon"}, "invalid_token"),
])
def test_bad_tokens_are_rejected_with_reason(claims, code):
    settings.cache_clear()
    with pytest.raises(HTTPException) as error:
        verify_token(token(**claims))
    assert error.value.status_code == 401
    assert error.value.detail["code"] == code
    settings.cache_clear()


def test_forged_signature_is_rejected():
    settings.cache_clear()
    claims = {"sub": str(uuid.uuid4()), "session_id": str(uuid.uuid4()),
        "iss": ISSUER, "aud": "authenticated",
        "exp": int(time.time()) + 120}
    forged = jwt.encode(claims, "attacker-controlled-signing-key-long-enough-for-HMAC", algorithm="HS256")
    with pytest.raises(HTTPException) as error:
        verify_token(forged)
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "invalid_token"
    settings.cache_clear()


def test_modified_signed_claim_is_rejected():
    settings.cache_clear()
    original = token()
    header, payload, _signature = original.split(".")
    modified_claims = jwt.decode(original, SECRET, algorithms=["HS256"], options={"verify_signature": False})
    modified_claims["sub"] = str(uuid.uuid4())
    modified_payload = base64.urlsafe_b64encode(json.dumps(
        modified_claims, separators=(",", ":"), sort_keys=True).encode()).rstrip(b"=").decode()
    tampered = f"{header}.{modified_payload}.{_signature}"
    with pytest.raises(HTTPException) as error:
        verify_token(tampered)
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "invalid_token"
    settings.cache_clear()


def test_wrong_jwt_algorithm_is_rejected():
    settings.cache_clear()
    claims = {"sub": str(uuid.uuid4()), "session_id": str(uuid.uuid4()),
        "iss": ISSUER, "aud": "authenticated",
        "exp": int(time.time()) + 120}
    wrong_algorithm = jwt.encode(claims,
        SECRET + "-test-only-extra-key-material-for-SHA512", algorithm="HS512")
    with pytest.raises(HTTPException) as error:
        verify_token(wrong_algorithm)
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "invalid_token"
    settings.cache_clear()


@pytest.mark.parametrize("missing_claim", ["sub", "exp", "iss", "aud", "session_id"])
def test_required_identity_and_validation_claims_cannot_be_omitted(missing_claim):
    settings.cache_clear()
    claims = {"sub": str(uuid.uuid4()), "session_id": str(uuid.uuid4()),
        "iss": ISSUER, "aud": "authenticated",
        "exp": int(time.time()) + 120}
    claims.pop(missing_claim)
    unsigned_requirements = jwt.encode(claims, SECRET, algorithm="HS256")
    with pytest.raises(HTTPException) as error:
        verify_token(unsigned_requirements)
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "invalid_token"
    settings.cache_clear()


def test_invalid_subject_is_rejected():
    settings.cache_clear()
    with pytest.raises(HTTPException) as error:
        verify_token(token(sub="not-a-user-uuid"))
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "invalid_token"
    settings.cache_clear()


def test_jwks_connection_failure_returns_unavailable_without_accepting_token(monkeypatch):
    from jwt.exceptions import PyJWKClientConnectionError
    from app import auth

    settings.cache_clear()
    monkeypatch.setenv("SUPABASE_JWT_MODE", "jwks")
    monkeypatch.setattr(auth, "_jwks", lambda: type("Jwks", (), {
        "get_signing_key_from_jwt": lambda _self, _token: (_ for _ in ()).throw(
            PyJWKClientConnectionError("network unavailable"))
    })())

    with pytest.raises(HTTPException) as error:
        auth.verify_token("not-a-real-token")

    assert error.value.status_code == 503
    assert error.value.detail["code"] == "jwks_unavailable"
    settings.cache_clear()


def test_jwks_unknown_key_is_rejected_as_invalid_token(monkeypatch):
    from jwt.exceptions import PyJWKClientError
    from app import auth

    settings.cache_clear()
    monkeypatch.setenv("SUPABASE_JWT_MODE", "jwks")
    monkeypatch.setattr(auth, "_jwks", lambda: type("Jwks", (), {
        "get_signing_key_from_jwt": lambda _self, _token: (_ for _ in ()).throw(
            PyJWKClientError("unknown signing key"))
    })())

    with pytest.raises(HTTPException) as error:
        auth.verify_token("not-a-real-token")

    assert error.value.status_code == 401
    assert error.value.detail["code"] == "invalid_token"
    settings.cache_clear()


def test_missing_bearer_is_rejected_before_database_identity_lookup(database):
    db = database()
    with pytest.raises(HTTPException) as error:
        authenticated_principal(None, db)
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "missing_token"
    db.close()


def test_valid_token_for_missing_profile_is_denied_and_not_recreated(database):
    settings.cache_clear()
    user_id = uuid.uuid4()
    credentials = HTTPAuthorizationCredentials(scheme="Bearer", credentials=token(sub=str(user_id)))
    db = database()
    from app.auth import authenticated_profile
    principal = authenticated_principal(credentials, db)
    from app.models import Profile

    with pytest.raises(HTTPException) as error:
        authenticated_profile(principal, db)
    assert error.value.status_code == 403
    assert error.value.detail["code"] == "profile_not_provisioned"
    assert db.get(Profile, user_id) is None
    db.close()
    settings.cache_clear()


def test_logout_endpoint_revokes_session_before_local_token_expiry(database, monkeypatch):
    from app.auth import Principal, authenticated_principal
    from app.routers import revoke_current_session
    from app.models import RevokedAuthSession
    from types import SimpleNamespace

    monkeypatch.setattr("app.auth.settings", lambda: SimpleNamespace(
        supabase_session_validation="local"))
    principal = Principal(uuid.uuid4(), None, uuid.uuid4(), int(time.time()) + 600)
    db = database()
    assert revoke_current_session(principal, db) == {"revoked": True}
    revoked_row = db.get(RevokedAuthSession, principal.session_id)
    assert revoked_row is not None

    monkeypatch.setattr("app.auth.verify_token", lambda _token: principal)
    credentials = HTTPAuthorizationCredentials(scheme="Bearer", credentials="valid-test-token")
    with pytest.raises(HTTPException) as error:
        authenticated_principal(credentials, db)
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "session_revoked"
    db.close()


def test_revocation_for_another_user_cannot_be_reused(database, monkeypatch):
    from types import SimpleNamespace
    from app.auth import Principal, authenticated_principal
    from app import auth
    from app.models import RevokedAuthSession

    principal = Principal(uuid.uuid4(), None, uuid.uuid4(), int(time.time()) + 600)
    monkeypatch.setattr(auth, "settings", lambda: SimpleNamespace(
        supabase_session_validation="local"))
    monkeypatch.setattr(auth, "verify_token", lambda _token: principal)
    db = database()
    db.add(RevokedAuthSession(session_id=principal.session_id, user_id=uuid.uuid4(),
                              expires_at=datetime.fromtimestamp(principal.expires_at, timezone.utc)))
    db.commit()
    with pytest.raises(HTTPException) as error:
        authenticated_principal(
            HTTPAuthorizationCredentials(scheme="Bearer", credentials="unused"), db)
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "session_revoked"
    db.close()


def test_revoked_supabase_session_is_denied_even_when_jwt_is_signed(monkeypatch):
    from types import SimpleNamespace
    from app import auth

    principal = auth.Principal(uuid.uuid4(), None, uuid.uuid4(), int(time.time()) + 120)
    monkeypatch.setattr(auth, "settings", lambda: SimpleNamespace(
        supabase_session_validation="supabase_db"))
    monkeypatch.setattr(auth, "verify_token", lambda _token: principal)

    class Result:
        def first(self):
            return None

    class FakeDb:
        def get(self, *_args):
            return None

        def get_bind(self):
            return SimpleNamespace(dialect=SimpleNamespace(name="postgresql"))

        def execute(self, *_args):
            return Result()

    credentials = HTTPAuthorizationCredentials(scheme="Bearer", credentials="valid-test-token")
    with pytest.raises(HTTPException) as error:
        authenticated_principal(credentials, FakeDb())
    assert error.value.status_code == 401
    assert error.value.detail["code"] == "session_revoked"


def test_supabase_session_store_failure_fails_closed(monkeypatch):
    from types import SimpleNamespace
    from sqlalchemy.exc import OperationalError
    from app import auth

    principal = auth.Principal(uuid.uuid4(), None, uuid.uuid4(), int(time.time()) + 120)
    monkeypatch.setattr(auth, "settings", lambda: SimpleNamespace(
        supabase_session_validation="supabase_db"))
    monkeypatch.setattr(auth, "verify_token", lambda _token: principal)

    class FakeDb:
        def get(self, *_args):
            return None

        def get_bind(self):
            return SimpleNamespace(dialect=SimpleNamespace(name="postgresql"))

        def execute(self, *_args):
            raise OperationalError("SELECT auth.sessions", {}, Exception("permission denied"))

    credentials = HTTPAuthorizationCredentials(scheme="Bearer", credentials="valid-test-token")
    with pytest.raises(HTTPException) as error:
        authenticated_principal(credentials, FakeDb())
    assert error.value.status_code == 503
    assert error.value.detail["code"] == "session_validation_unavailable"
