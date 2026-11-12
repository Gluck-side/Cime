import uuid
from dataclasses import dataclass
from functools import lru_cache
from typing import Annotated, Any

import jwt
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jwt.exceptions import ExpiredSignatureError
from jwt.jwks_client import PyJWKClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.db import get_db
from app.models import Profile, Role


@dataclass(frozen=True)
class Principal:
    id: uuid.UUID
    phone: str | None


@lru_cache
def _jwks() -> PyJWKClient:
    cfg = settings()
    return PyJWKClient(f"{cfg.supabase_url.rstrip('/')}/auth/v1/.well-known/jwks.json",
                       cache_jwk_set=True, lifespan=cfg.jwt_jwks_cache_seconds, timeout=5)


def verify_token(token: str) -> Principal:
    cfg = settings()
    try:
        if cfg.supabase_jwt_mode == "hs256_legacy":
            if not cfg.supabase_jwt_secret:
                raise ValueError("secret absent")
            key: Any = cfg.supabase_jwt_secret.get_secret_value()
            algorithms = ["HS256"]
        else:
            signing_key = _jwks().get_signing_key_from_jwt(token)
            key, algorithms = signing_key.key, [signing_key.algorithm_name]
        claims = jwt.decode(token, key, algorithms=algorithms,
                            audience=cfg.supabase_jwt_audience, issuer=cfg.supabase_jwt_issuer,
                            options={"require": ["sub", "exp", "iss", "aud"]})
        return Principal(uuid.UUID(str(claims["sub"])), claims.get("phone"))
    except ExpiredSignatureError as exc:
        raise HTTPException(401, {"code": "token_expired", "message": "Session expirée; renouvelez le jeton."}) from exc
    except (jwt.InvalidTokenError, KeyError, ValueError, TypeError) as exc:
        raise HTTPException(401, {"code": "invalid_token", "message": "Jeton d’accès invalide."}) from exc
    except Exception as exc:
        raise HTTPException(503, {"code": "auth_unavailable", "message": "Vérification d’identité indisponible."}) from exc


bearer = HTTPBearer(auto_error=False)


def authenticated_profile(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
    db: Annotated[Session, Depends(get_db)],
) -> Profile:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(401, {"code": "missing_token", "message": "Jeton Bearer requis."})
    principal = verify_token(credentials.credentials)
    profile = db.scalar(select(Profile).where(Profile.id == principal.id))
    if profile is None:
        profile = Profile(id=principal.id, phone_number=principal.phone, role=Role.merchant)
        db.add(profile)
        try:
            db.commit()
        except Exception:
            db.rollback()
            profile = db.scalar(select(Profile).where(Profile.id == principal.id))
            if profile is None:
                raise
        else:
            db.refresh(profile)
    return profile


def current_profile(profile: Annotated[Profile, Depends(authenticated_profile)]) -> Profile:
    if profile.must_change_pin:
        raise HTTPException(403, {
            "code": "password_change_required",
            "message": "Changez votre mot de passe temporaire avant de continuer.",
        })
    return profile


AuthenticatedProfile = Annotated[Profile, Depends(authenticated_profile)]
CurrentProfile = Annotated[Profile, Depends(current_profile)]
