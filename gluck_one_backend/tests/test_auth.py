import time
import uuid

import jwt
import pytest
from fastapi import HTTPException

from app.auth import verify_token
from app.config import settings

SECRET = "test-only-secret-key-with-32-bytes-or-more"
ISSUER = "https://test-project.supabase.co/auth/v1"


def token(**overrides):
    claims = {"sub": str(uuid.uuid4()), "iss": ISSUER, "aud": "authenticated",
              "role": "authenticated", "exp": int(time.time()) + 120,
              "user_metadata": {"role": "admin"}}
    claims.update(overrides)
    return jwt.encode(claims, SECRET, algorithm="HS256")


def test_local_signature_verifies_and_returns_identity_only():
    settings.cache_clear()
    principal = verify_token(token())
    assert isinstance(principal.id, uuid.UUID)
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
