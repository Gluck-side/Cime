from functools import lru_cache
from urllib.parse import urlparse

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_env: str = "development"
    database_url: str = "sqlite:///./gluck_one.db"
    cors_origins: list[str] = ["http://localhost:5173", "http://127.0.0.1:5173"]
    supabase_url: str = "https://your-project-ref.supabase.co"
    supabase_jwt_issuer: str = "https://your-project-ref.supabase.co/auth/v1"
    supabase_jwt_audience: str = "authenticated"
    supabase_jwt_mode: str = "jwks"
    supabase_session_validation: str = "supabase_db"
    supabase_jwt_secret: SecretStr | None = None
    supabase_service_role_key: SecretStr | None = None
    jwt_jwks_cache_seconds: int = 600
    yengapay_api_key: SecretStr | None = None
    yengapay_base_url: str = "https://api.sandbox.yengapay.com/api/v1"
    yengapay_organization_id: str | None = None
    yengapay_project_id: str | None = None
    yengapay_webhook_secret: SecretStr | None = None
    paydunya_master_key: SecretStr | None = None
    paydunya_private_key: SecretStr | None = None
    paydunya_token: SecretStr | None = None
    paydunya_mode: str = "test"
    paydunya_live_enabled: bool = False
    paydunya_currency: str | None = None
    paydunya_store_name: str = "CIME"
    paydunya_callback_url: str | None = None
    paydunya_return_url: str | None = None
    paydunya_cancel_url: str | None = None
    subscription_grace_days: int = Field(default=7, ge=0)
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @field_validator("yengapay_base_url")
    @classmethod
    def validate_yengapay_base_url(cls, value: str) -> str:
        normalized = value.rstrip("/")
        allowed = {
            "https://api.sandbox.yengapay.com/api/v1",
            "https://api.yengapay.com/api/v1",
        }
        if normalized not in allowed:
            raise ValueError("YENGAPAY_BASE_URL doit utiliser l’endpoint officiel Sandbox ou Production.")
        return normalized

    @field_validator("paydunya_mode")
    @classmethod
    def validate_paydunya_mode(cls, value: str) -> str:
        normalized = value.strip().lower()
        if normalized not in {"test", "live"}:
            raise ValueError("PAYDUNYA_MODE doit être `test` ou `live`.")
        return normalized

    @field_validator("paydunya_currency")
    @classmethod
    def validate_paydunya_currency(cls, value: str | None) -> str | None:
        normalized = value.strip().upper() if value else None
        if normalized not in (None, "XOF"):
            raise ValueError("PAYDUNYA_CURRENCY doit confirmer la devise XOF attendue.")
        return normalized

    @model_validator(mode="after")
    def validate_production_settings(self):
        environment = self.app_env.strip().lower()
        jwt_mode = self.supabase_jwt_mode.strip().lower()
        session_validation = self.supabase_session_validation.strip().lower()
        if jwt_mode not in {"jwks", "hs256_legacy"}:
            raise ValueError("SUPABASE_JWT_MODE doit être `jwks` ou `hs256_legacy`.")
        if session_validation not in {"supabase_db", "local"}:
            raise ValueError("SUPABASE_SESSION_VALIDATION doit être `supabase_db` ou `local`.")
        if environment in {"staging", "production"}:
            if jwt_mode != "jwks":
                raise ValueError("Les jetons JWT legacy sont interdits en staging et en production.")
            if session_validation != "supabase_db":
                raise ValueError("La validation des sessions Supabase est obligatoire en staging et en production.")
            if not self.database_url.lower().startswith(("postgresql://", "postgresql+")):
                raise ValueError("DATABASE_URL doit pointer vers PostgreSQL pour valider auth.sessions.")
        if self.paydunya_live_enabled and (
                self.paydunya_mode != "live" or self.app_env.lower() != "production"):
            raise ValueError(
                "PAYDUNYA_LIVE_ENABLED ne peut être activé qu’avec "
                "PAYDUNYA_MODE=live et APP_ENV=production.")
        if self.paydunya_mode == "live" and not self.paydunya_live_enabled:
            raise ValueError(
                "Le mode PayDunya Live exige PAYDUNYA_LIVE_ENABLED=true; "
                "les paiements réels restent désactivés par défaut.")
        if self.paydunya_live_enabled:
            if not all((self.paydunya_master_key and self.paydunya_master_key.get_secret_value().strip(),
                        self.paydunya_private_key and self.paydunya_private_key.get_secret_value().strip(),
                        self.paydunya_token and self.paydunya_token.get_secret_value().strip())):
                raise ValueError("Les trois clés PayDunya Live sont requises avant d’autoriser le mode Live.")
            if self.paydunya_currency != "XOF":
                raise ValueError("PAYDUNYA_CURRENCY=XOF doit être confirmé avant d’autoriser le mode Live.")
            try:
                callback = urlparse(self.paydunya_callback_url or "")
                callback_port = callback.port
            except ValueError as exc:
                raise ValueError("PAYDUNYA_CALLBACK_URL doit être une URL HTTPS valide.") from exc
            if (callback.scheme != "https" or not callback.hostname
                    or callback_port not in (None, 443) or callback.username
                    or callback.password or callback.query or callback.fragment):
                raise ValueError(
                    "PAYDUNYA_CALLBACK_URL HTTPS public doit être configurée avant le mode Live.")
        if environment != "production":
            return self
        issues = []
        if self.yengapay_base_url != "https://api.yengapay.com/api/v1":
            issues.append("YENGAPAY_BASE_URL doit utiliser l’endpoint Production en environnement production.")
        if not self.database_url.lower().startswith(("postgresql://", "postgresql+")):
            issues.append("DATABASE_URL doit pointer vers PostgreSQL.")
        if (not self.supabase_url.startswith("https://") or
                "your-project-ref" in self.supabase_url):
            issues.append("SUPABASE_URL doit être l’URL HTTPS réelle du projet.")
        if (not self.supabase_jwt_issuer.startswith("https://") or
                "your-project-ref" in self.supabase_jwt_issuer):
            issues.append("SUPABASE_JWT_ISSUER doit être l’émetteur HTTPS réel.")
        if not self.cors_origins or any(
                not origin.startswith("https://") or origin == "*"
                for origin in self.cors_origins):
            issues.append("CORS_ORIGINS doit contenir uniquement les origines HTTPS exactes.")
        if issues:
            raise ValueError("Configuration de production invalide : " + " ".join(issues))
        return self


@lru_cache
def settings() -> Settings:
    return Settings()
