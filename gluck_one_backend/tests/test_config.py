import pytest
from pydantic import ValidationError

from app.config import Settings


def test_production_configuration_rejects_sqlite_default():
    with pytest.raises(ValidationError, match="DATABASE_URL doit pointer vers PostgreSQL"):
        Settings(app_env="production")


def test_production_configuration_accepts_explicit_secure_endpoints():
    settings = Settings(
        app_env="production",
        database_url="postgresql+psycopg://db.example/gluck",
        supabase_url="https://project-ref.supabase.co",
        supabase_jwt_issuer="https://project-ref.supabase.co/auth/v1",
        cors_origins=["https://admin.example.com"],
        yengapay_base_url="https://api.yengapay.com/api/v1",
    )
    assert settings.app_env == "production"


def test_subscription_grace_days_is_configurable_and_non_negative():
    assert Settings(subscription_grace_days=12).subscription_grace_days == 12
    with pytest.raises(ValidationError):
        Settings(subscription_grace_days=-1)


def test_yengapay_accepts_only_official_sandbox_or_production_endpoints():
    assert Settings(yengapay_base_url="https://api.sandbox.yengapay.com/api/v1/").yengapay_base_url == "https://api.sandbox.yengapay.com/api/v1"
    assert Settings(yengapay_base_url="https://api.yengapay.com/api/v1").yengapay_base_url == "https://api.yengapay.com/api/v1"
    with pytest.raises(ValidationError, match="endpoint officiel"):
        Settings(yengapay_base_url="https://attacker.example/api/v1")


def test_production_configuration_rejects_yengapay_sandbox_endpoint():
    with pytest.raises(ValidationError, match="endpoint Production"):
        Settings(app_env="production", database_url="postgresql://db.example/gluck",
            supabase_url="https://project-ref.supabase.co",
            supabase_jwt_issuer="https://project-ref.supabase.co/auth/v1",
            cors_origins=["https://admin.example.com"])
