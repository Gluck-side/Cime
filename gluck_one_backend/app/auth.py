import uuid
from dataclasses import dataclass
from functools import lru_cache
from typing import Annotated, Any

import jwt
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jwt.exceptions import (
    ExpiredSignatureError,
    PyJWKClientConnectionError,
    PyJWKClientError,
)
from jwt.jwks_client import PyJWKClient
from sqlalchemy import select, text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.config import settings
from app.db import get_db
from app.models import Profile, RevokedAuthSession

ALLOWED_JWKS_ALGORITHMS = ("ES256", "RS256")


@dataclass(frozen=True)
class Principal:
    id: uuid.UUID
    phone: str | None
    session_id: uuid.UUID
    expires_at: int


@lru_cache
def _jwks() -> PyJWKClient:
    cfg = settings()
    return PyJWKClient(f"{cfg.supabase_url.rstrip('/')}/auth/v1/.well-known/jwks.json",
                       cache_jwk_set=True, lifespan=cfg.jwt_jwks_cache_seconds, timeout=5)


def verify_token(token: str) -> Principal:
    cfg = settings()
    try:
        if cfg.supabase_jwt_mode == "hs256_legacy":
            if cfg.app_env.strip().lower() in {"staging", "production"}:
                raise ValueError("legacy JWT disabled")
            if not cfg.supabase_jwt_secret:
                raise ValueError("secret absent")
            key: Any = cfg.supabase_jwt_secret.get_secret_value()
            algorithms = ["HS256"]
        else:
            signing_key = _jwks().get_signing_key_from_jwt(token)
            if signing_key.algorithm_name not in ALLOWED_JWKS_ALGORITHMS:
                raise ValueError("algorithm not allowed")
            key, algorithms = signing_key.key, list(ALLOWED_JWKS_ALGORITHMS)
        claims = jwt.decode(token, key, algorithms=algorithms,
                            audience=cfg.supabase_jwt_audience, issuer=cfg.supabase_jwt_issuer,
                            options={"require": ["sub", "exp", "iss", "aud", "session_id"]})
        return Principal(uuid.UUID(str(claims["sub"])), claims.get("phone"),
                         uuid.UUID(str(claims["session_id"])), int(claims["exp"]))
    except PyJWKClientConnectionError as exc:
        raise HTTPException(503, {
            "code": "jwks_unavailable",
            "message": "La validation de connexion est temporairement indisponible.",
        }) from exc
    except ExpiredSignatureError as exc:
        raise HTTPException(401, {"code": "token_expired", "message": "Session expirée; renouvelez le jeton."}) from exc
    except (jwt.InvalidTokenError, PyJWKClientError, KeyError, ValueError, TypeError) as exc:
        raise HTTPException(401, {"code": "invalid_token", "message": "Jeton d’accès invalide."}) from exc
    except Exception as exc:
        raise HTTPException(503, {"code": "auth_unavailable", "message": "Vérification d’identité indisponible."}) from exc


bearer = HTTPBearer(auto_error=False)


def authenticated_principal(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
    db: Annotated[Session, Depends(get_db)],
) -> Principal:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(401, {"code": "missing_token", "message": "Jeton Bearer requis."})
    principal = verify_token(credentials.credentials)

    try:
        revoked = db.get(RevokedAuthSession, principal.session_id)
    except SQLAlchemyError as exc:
        raise HTTPException(503, {"code": "session_validation_unavailable",
                                  "message": "La validation de session Supabase est indisponible."}) from exc
    if revoked is not None:
        raise HTTPException(401, {"code": "session_revoked", "message": "Cette session a été révoquée."})

    cfg = settings()
    if cfg.supabase_session_validation == "supabase_db":
        if db.get_bind().dialect.name != "postgresql":
            raise HTTPException(503, {"code": "session_validation_unavailable",
                                      "message": "La validation de session Supabase est indisponible."})
        try:
            active = db.execute(text(
                "SELECT 1 FROM auth.sessions WHERE id = :session_id AND user_id = :user_id LIMIT 1"),
                {"session_id": principal.session_id, "user_id": principal.id},
            ).first()
        except SQLAlchemyError as exc:
            raise HTTPException(503, {"code": "session_validation_unavailable",
                                      "message": "La validation de session Supabase est indisponible."}) from exc
        if active is None:
            raise HTTPException(401, {"code": "session_revoked", "message": "Cette session Supabase n’est plus active."})
    return principal


def authenticated_profile(
    principal: Annotated[Principal, Depends(authenticated_principal)],
    db: Annotated[Session, Depends(get_db)],
) -> Profile:
    profile = db.scalar(select(Profile).where(Profile.id == principal.id))
    if profile is None:
        raise HTTPException(403, {"code": "profile_not_provisioned",
                                  "message": "Le profil de ce compte n’est pas provisionné. Contactez le support."})
    return profile


def current_profile(profile: Annotated[Profile, Depends(authenticated_profile)]) -> Profile:
    if profile.must_change_pin:
        raise HTTPException(403, {
            "code": "password_change_required",
            "message": "Changez votre mot de passe temporaire avant de continuer.",
        })
    return profile


AuthenticatedProfile = Annotated[Profile, Depends(authenticated_profile)]
AuthenticatedPrincipal = Annotated[Principal, Depends(authenticated_principal)]
CurrentProfile = Annotated[Profile, Depends(current_profile)]
