import pytest
from pydantic import ValidationError

from app.config import Settings


@pytest.fixture(autouse=True)
def configured_jwks_test_mode(monkeypatch):
    monkeypatch.setenv("SUPABASE_JWT_MODE", "jwks")
    monkeypatch.setenv("SUPABASE_SESSION_VALIDATION", "supabase_db")


def test_local_cors_defaults_include_super_admin_dev_and_preview_origin():
    origins = Settings(_env_file=None).cors_origins
    assert "http://localhost:5174" in origins
    assert "http://127.0.0.1:5174" in origins


def test_production_configuration_rejects_sqlite_default():
    with pytest.raises(ValidationError, match="DATABASE_URL doit pointer vers PostgreSQL"):
        Settings(app_env="production")


def test_production_configuration_accepts_explicit_secure_endpoints():
    settings = Settings(
        app_env="production",
        database_url="postgresql+psycopg://db.example/gluck",
        supabase_url="https://project-ref.supabase.co",
        supabase_jwt_issuer="https://project-ref.supabase.co/auth/v1",
        super_admin_owner_user_id="e9a2d7de-bb4a-4afc-a9cc-f9f438d1e082",
        cors_origins=["https://admin.example.com"],
        yengapay_base_url="https://api.yengapay.com/api/v1",
    )
    assert settings.app_env == "production"


def test_staging_and_production_require_explicit_super_admin_owner():
    for environment in ("staging", "production"):
        with pytest.raises(ValidationError, match="SUPER_ADMIN_OWNER_USER_ID"):
            Settings(
                app_env=environment,
                database_url="postgresql+psycopg://db.example/gluck",
                supabase_url="https://project-ref.supabase.co",
                supabase_jwt_issuer="https://project-ref.supabase.co/auth/v1",
                cors_origins=["https://admin.example.com"],
                yengapay_base_url="https://api.yengapay.com/api/v1",
            )


def test_staging_and_production_reject_legacy_jwt_mode():
    production = {
        "app_env": "production",
        "database_url": "postgresql+psycopg://db.example/gluck",
        "supabase_url": "https://project-ref.supabase.co",
        "supabase_jwt_issuer": "https://project-ref.supabase.co/auth/v1",
        "super_admin_owner_user_id": "e9a2d7de-bb4a-4afc-a9cc-f9f438d1e082",
        "cors_origins": ["https://admin.example.com"],
        "yengapay_base_url": "https://api.yengapay.com/api/v1",
    }
    with pytest.raises(ValidationError, match="JWT legacy sont interdits"):
        Settings(**production, supabase_jwt_mode="hs256_legacy")
    with pytest.raises(ValidationError, match="JWT legacy sont interdits"):
        Settings(**{**production, "app_env": "staging"}, supabase_jwt_mode="hs256_legacy")


def test_staging_and_production_require_database_session_validation():
    production = {
        "app_env": "production",
        "database_url": "postgresql+psycopg://db.example/gluck",
        "supabase_url": "https://project-ref.supabase.co",
        "supabase_jwt_issuer": "https://project-ref.supabase.co/auth/v1",
        "super_admin_owner_user_id": "e9a2d7de-bb4a-4afc-a9cc-f9f438d1e082",
        "cors_origins": ["https://admin.example.com"],
        "yengapay_base_url": "https://api.yengapay.com/api/v1",
    }
    with pytest.raises(ValidationError, match="validation des sessions Supabase est obligatoire"):
        Settings(**production, supabase_session_validation="local")
    with pytest.raises(ValidationError, match="DATABASE_URL doit pointer vers PostgreSQL"):
        Settings(**{**production, "app_env": "staging", "database_url": "sqlite:///./local.db"})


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


def test_paydunya_live_requires_production_and_explicit_enable_flag():
    production = {
        "app_env": "production",
        "database_url": "postgresql+psycopg://db.example/gluck",
        "supabase_url": "https://project-ref.supabase.co",
        "supabase_jwt_issuer": "https://project-ref.supabase.co/auth/v1",
        "super_admin_owner_user_id": "e9a2d7de-bb4a-4afc-a9cc-f9f438d1e082",
        "cors_origins": ["https://admin.example.com"],
        "yengapay_base_url": "https://api.yengapay.com/api/v1",
    }
    with pytest.raises(ValidationError, match="PAYDUNYA_LIVE_ENABLED=true"):
        Settings(**production, paydunya_mode="live")

    with pytest.raises(ValidationError, match="APP_ENV=production"):
        Settings(app_env="staging", database_url="postgresql+psycopg://db.example/gluck",
            supabase_url="https://project-ref.supabase.co",
            supabase_jwt_issuer="https://project-ref.supabase.co/auth/v1",
            cors_origins=["https://admin.example.com"],
            paydunya_mode="live", paydunya_live_enabled=True)

    live = Settings(**production, paydunya_mode="live", paydunya_live_enabled=True,
        paydunya_currency="XOF", paydunya_master_key="live-test-master",
        paydunya_private_key="live-test-private", paydunya_token="live-test-token",
        paydunya_callback_url="https://api.example.com/api/v1/webhooks/paydunya")
    assert live.paydunya_mode == "live"
    assert live.paydunya_live_enabled is True


def test_paydunya_live_requires_credentials_xof_and_https_ipn():
    with pytest.raises(ValidationError, match="trois clés PayDunya Live"):
        Settings(app_env="production", database_url="postgresql+psycopg://db.example/gluck",
            supabase_url="https://project-ref.supabase.co",
            supabase_jwt_issuer="https://project-ref.supabase.co/auth/v1",
            cors_origins=["https://admin.example.com"],
            yengapay_base_url="https://api.yengapay.com/api/v1",
            paydunya_mode="live", paydunya_live_enabled=True)

    production = {
        "app_env": "production",
        "database_url": "postgresql+psycopg://db.example/gluck",
        "supabase_url": "https://project-ref.supabase.co",
        "supabase_jwt_issuer": "https://project-ref.supabase.co/auth/v1",
        "super_admin_owner_user_id": "e9a2d7de-bb4a-4afc-a9cc-f9f438d1e082",
        "cors_origins": ["https://admin.example.com"],
        "yengapay_base_url": "https://api.yengapay.com/api/v1",
        "paydunya_mode": "live",
        "paydunya_live_enabled": True,
        "paydunya_currency": "XOF",
        "paydunya_master_key": "live-test-master",
        "paydunya_private_key": "live-test-private",
        "paydunya_token": "live-test-token",
    }
    with pytest.raises(ValidationError, match="CALLBACK_URL"):
        Settings(**production, paydunya_callback_url="http://localhost/ipn")


def test_live_enable_flag_cannot_be_set_while_mode_is_test():
    with pytest.raises(ValidationError, match="PAYDUNYA_MODE=live"):
        Settings(paydunya_mode="test", paydunya_live_enabled=True)

