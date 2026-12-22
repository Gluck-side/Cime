from functools import lru_cache
import json
import re
from typing import Annotated
from urllib.parse import urlparse
from uuid import UUID

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class Settings(BaseSettings):
    app_env: str = "development"
    database_url: str = "sqlite:///./gluck_one.db"
    cors_origins: list[str] = [
        "http://localhost:5173",
        "http://127.0.0.1:5173",
        "http://localhost:5174",
        "http://127.0.0.1:5174",
    ]
    supabase_url: str = "https://your-project-ref.supabase.co"
    supabase_jwt_issuer: str = "https://your-project-ref.supabase.co/auth/v1"
    supabase_jwt_audience: str = "authenticated"
    supabase_jwt_mode: str = "jwks"
    supabase_session_validation: str = "supabase_db"
    supabase_jwt_secret: SecretStr | None = None
    supabase_service_role_key: SecretStr | None = None
    # Stable Supabase Auth user id allowed to hold the sole Super Admin role.
    super_admin_owner_user_id: UUID | None = None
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
    twilio_account_sid: str | None = None
    twilio_auth_token: SecretStr | None = None
    twilio_whatsapp_from: str | None = None
    twilio_webhook_base_url: str | None = None
    twilio_whatsapp_allowed_recipients: Annotated[list[str], NoDecode] = Field(default_factory=list)
    firebase_service_account_json: SecretStr | None = None
    notification_dispatch_secret: SecretStr | None = None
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

    @field_validator("twilio_account_sid")
    @classmethod
    def validate_twilio_account_sid(cls, value: str | None) -> str | None:
        normalized = value.strip() if value else None
        if normalized and not re.fullmatch(r"AC[0-9a-fA-F]{32}", normalized):
            raise ValueError("TWILIO_ACCOUNT_SID doit être un SID de compte Twilio valide.")
        return normalized

    @field_validator("notification_dispatch_secret")
    @classmethod
    def validate_notification_dispatch_secret(cls, value: SecretStr | None) -> SecretStr | None:
        if value is not None and len(value.get_secret_value()) < 32:
            raise ValueError("NOTIFICATION_DISPATCH_SECRET doit contenir au moins 32 caractères.")
        return value

    @field_validator("twilio_whatsapp_from")
    @classmethod
    def validate_twilio_whatsapp_from(cls, value: str | None) -> str | None:
        normalized = value.strip() if value else None
        if normalized and not re.fullmatch(r"whatsapp:\+[1-9][0-9]{7,14}", normalized):
            raise ValueError("TWILIO_WHATSAPP_FROM doit utiliser le format whatsapp:+E164.")
        return normalized

    @field_validator("twilio_auth_token", mode="before")
    @classmethod
    def validate_twilio_auth_token(cls, value):
        if value is None or (isinstance(value, str) and not value.strip()):
            return None
        return value

    @field_validator("twilio_webhook_base_url")
    @classmethod
    def validate_twilio_webhook_base_url(cls, value: str | None) -> str | None:
        normalized = value.strip().rstrip("/") if value else None
        if not normalized:
            return None
        parsed = urlparse(normalized)
        try:
            port = parsed.port
        except ValueError as exc:
            raise ValueError("TWILIO_WEBHOOK_BASE_URL doit être une URL HTTPS valide.") from exc
        if (parsed.scheme != "https" or not parsed.hostname or port not in (None, 443)
                or parsed.username or parsed.password or parsed.path not in ("", "/")
                or parsed.query or parsed.fragment):
            raise ValueError("TWILIO_WEBHOOK_BASE_URL doit être une origine HTTPS publique, sans chemin ni identifiants.")
        return normalized

    @field_validator("twilio_whatsapp_allowed_recipients", mode="before")
    @classmethod
    def parse_twilio_whatsapp_allowed_recipients(cls, value):
        if value in (None, ""):
            return []
        if isinstance(value, str):
            raw = value.strip()
            try:
                parsed = json.loads(raw)
            except json.JSONDecodeError:
                parsed = raw
            if isinstance(parsed, list):
                return parsed
            if isinstance(parsed, str):
                return [item.strip() for item in parsed.split(",") if item.strip()]
            raise ValueError("TWILIO_WHATSAPP_ALLOWED_RECIPIENTS doit être un tableau JSON ou une liste séparée par des virgules.")
        return value

    @field_validator("twilio_whatsapp_allowed_recipients")
    @classmethod
    def validate_twilio_whatsapp_allowed_recipients(cls, value: list[str]) -> list[str]:
        recipients = [item.strip() for item in value]
        if len(recipients) > 4:
            raise ValueError("Le compte Twilio Trial est limité à cinq numéros vérifiés au total; le numéro du compte en utilise un, quatre destinataires supplémentaires au maximum sont autorisés.")
        if len(set(recipients)) != len(recipients):
            raise ValueError("La liste des destinataires WhatsApp autorisés contient un doublon.")
        if any(not re.fullmatch(r"\+[1-9][0-9]{7,14}", item) for item in recipients):
            raise ValueError("Chaque destinataire WhatsApp doit être un numéro au format E.164.")
        return recipients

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
            if self.super_admin_owner_user_id is None:
                raise ValueError("SUPER_ADMIN_OWNER_USER_ID doit identifier le compte propriétaire autorisé.")
        if self.paydunya_live_enabled and (
                self.paydunya_mode != "live" or self.app_env.lower() != "production"):
            raise ValueError(
                "PAYDUNYA_LIVE_ENABLED ne peut être activé qu’avec "
                "PAYDUNYA_MODE=live et APP_ENV=production.")
        if self.paydunya_mode == "live" and not self.paydunya_live_enabled:
            raise ValueError(
                "Le mode PayDunya Live exige PAYDUNYA_LIVE_ENABLED=true; "
                "les paiements réels restent désactivés par défaut.")
        twilio_values = (self.twilio_account_sid, self.twilio_auth_token,
                         self.twilio_whatsapp_from, self.twilio_webhook_base_url)
        twilio_present = bool(any(twilio_values) or self.twilio_whatsapp_allowed_recipients)
        if twilio_present and not all((self.twilio_account_sid,
                self.twilio_auth_token and self.twilio_auth_token.get_secret_value().strip(),
                self.twilio_whatsapp_from, self.twilio_webhook_base_url)):
            raise ValueError("La configuration Twilio exige SID, jeton, numéro WhatsApp et origine HTTPS du webhook.")
        if environment == "production" and twilio_present:
            raise ValueError("Cette intégration WhatsApp est réservée au Sandbox STAGING; configuration refusée en Production.")
        if twilio_present and self.twilio_whatsapp_from != "whatsapp:+14155238886":
            raise ValueError("TWILIO_WHATSAPP_FROM doit rester le numéro partagé du WhatsApp Sandbox.")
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

