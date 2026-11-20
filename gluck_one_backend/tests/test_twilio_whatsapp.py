import asyncio
from types import SimpleNamespace

import pytest
from pydantic import SecretStr, ValidationError
from starlette.datastructures import FormData

from app import twilio_routes
from app.config import Settings
from app.twilio_whatsapp import (SANDBOX_FROM, _twilio_signature, configured,
                                 recipient_allowed, send_sandbox_message,
                                 validate_twilio_signature)


TOKEN = "test-twilio-token-that-is-not-a-real-secret"
SID = "AC" + "1" * 32
RECIPIENT = "+22670123456"


def staging_settings(**overrides):
    values = {
        "app_env": "staging",
        "database_url": "postgresql://test:test@localhost/cime_test",
        "supabase_jwt_mode": "jwks",
        "supabase_session_validation": "supabase_db",
        "twilio_account_sid": SID,
        "twilio_auth_token": SecretStr(TOKEN),
        "twilio_whatsapp_from": SANDBOX_FROM,
        "twilio_webhook_base_url": "https://staging.example.test",
        "twilio_whatsapp_allowed_recipients": [RECIPIENT],
    }
    values.update(overrides)
    return Settings(**values)


def test_twilio_configuration_is_sandbox_only_and_recipient_allowlisted():
    cfg = staging_settings()
    assert configured(cfg)
    assert recipient_allowed(cfg, RECIPIENT)
    assert not recipient_allowed(cfg, "+22670111111")

    with pytest.raises(ValidationError, match="quatre destinataires"):
        staging_settings(twilio_whatsapp_allowed_recipients=[
            "+22670123451", "+22670123452", "+22670123453", "+22670123454", "+22670123455"])
    with pytest.raises(ValidationError, match="Sandbox STAGING"):
        staging_settings(app_env="production", supabase_url="https://test.supabase.co",
            supabase_jwt_issuer="https://test.supabase.co/auth/v1",
            cors_origins=["https://admin.example.test"],
            yengapay_base_url="https://api.yengapay.com/api/v1")
    with pytest.raises(ValidationError, match="Sandbox"):
        staging_settings(twilio_whatsapp_from="whatsapp:+22670123456")


def test_twilio_recipient_environment_accepts_json_array_or_single_e164(monkeypatch):
    values = {
        "APP_ENV": "staging",
        "DATABASE_URL": "postgresql://test:test@localhost/cime_test",
        "SUPABASE_JWT_MODE": "jwks",
        "SUPABASE_SESSION_VALIDATION": "supabase_db",
        "TWILIO_ACCOUNT_SID": SID,
        "TWILIO_AUTH_TOKEN": TOKEN,
        "TWILIO_WHATSAPP_FROM": SANDBOX_FROM,
        "TWILIO_WEBHOOK_BASE_URL": "https://staging.example.test",
    }
    for key, value in values.items():
        monkeypatch.setenv(key, value)

    monkeypatch.setenv("TWILIO_WHATSAPP_ALLOWED_RECIPIENTS", '["' + RECIPIENT + '"]')
    assert Settings(_env_file=None).twilio_whatsapp_allowed_recipients == [RECIPIENT]

    monkeypatch.setenv("TWILIO_WHATSAPP_ALLOWED_RECIPIENTS", RECIPIENT)
    assert Settings(_env_file=None).twilio_whatsapp_allowed_recipients == [RECIPIENT]


def test_signature_verification_covers_sorted_and_repeated_form_values():
    fields = {"From": "whatsapp:" + RECIPIENT, "Body": "bonjour",
              "MediaUrl0": ["https://media.example/a", "https://media.example/b"]}
    url = "https://staging.example.test/api/v1/webhooks/twilio/whatsapp/inbound"
    signature = _twilio_signature(TOKEN, url, fields)
    assert signature == "NkAsZvEna+ZOPq+2NMo1Rs4oOqY="
    assert validate_twilio_signature(TOKEN, url, fields, signature)
    assert not validate_twilio_signature(TOKEN, url, fields, signature + "x")
    assert not validate_twilio_signature(TOKEN, url + "?changed=1", fields, signature)
    assert not validate_twilio_signature(TOKEN, url, fields, None)


def test_urlencoded_inbound_webhook_parses_with_starlette(client, monkeypatch):
    cfg = staging_settings()
    monkeypatch.setattr(twilio_routes, "settings", lambda: cfg)
    sid = "SM" + "2" * 32
    path = "/api/v1/webhooks/twilio/whatsapp/inbound"
    fields = {"MessageSid": sid, "From": "whatsapp:" + RECIPIENT,
              "Body": "test formulaire"}
    signature = _twilio_signature(TOKEN, cfg.twilio_webhook_base_url + path, fields)

    response = client.post(path, data=fields,
        headers={"X-Twilio-Signature": signature})

    assert response.status_code == 200
    assert "message de test" in response.text


def test_inbound_webhook_requires_valid_signature_and_only_replies_to_allowlist(monkeypatch):
    cfg = staging_settings()
    monkeypatch.setattr(twilio_routes, "settings", lambda: cfg)
    sid = "SM" + "2" * 32
    url = cfg.twilio_webhook_base_url + "/api/v1/webhooks/twilio/whatsapp/inbound"
    allowed_fields = {"MessageSid": sid, "From": "whatsapp:" + RECIPIENT,
                      "Body": "Bonjour CIME"}
    allowed_signature = _twilio_signature(TOKEN, url, allowed_fields)
    class FakeDb:
        rows = []
        def add(self, row): self.rows.append(row)
        def commit(self): pass
        def scalar(self, query): return None
    def request_for(fields, signature):
        return SimpleNamespace(headers={"content-type":"application/x-www-form-urlencoded",
            "X-Twilio-Signature":signature}, scope={"query_string":b""},
            url=SimpleNamespace(path="/api/v1/webhooks/twilio/whatsapp/inbound"),
            body=lambda: asyncio.sleep(0, result=b""),
            form=lambda: asyncio.sleep(0, result=FormData(list(fields.items()))))
    response = asyncio.run(twilio_routes.inbound_message(request_for(allowed_fields, allowed_signature), FakeDb()))
    assert response.status_code == 200
    assert b"message de test" in response.body

    with pytest.raises(Exception) as rejected:
        asyncio.run(twilio_routes.inbound_message(request_for(allowed_fields, "invalid"), FakeDb()))
    assert getattr(rejected.value, "status_code", None) == 403

    unknown_fields = {"MessageSid": "SM" + "3" * 32,
                      "From": "whatsapp:+22670999999", "Body": "Bonjour"}
    unknown_signature = _twilio_signature(TOKEN, url, unknown_fields)
    unknown = asyncio.run(twilio_routes.inbound_message(request_for(unknown_fields, unknown_signature), FakeDb()))
    assert unknown.status_code == 200
    assert b"<Message>" not in unknown.body


def test_status_webhook_validates_signature_and_records_delivery_state(monkeypatch):
    cfg = staging_settings()
    monkeypatch.setattr(twilio_routes, "settings", lambda: cfg)
    sid = "SM" + "5" * 32
    url = cfg.twilio_webhook_base_url + "/api/v1/webhooks/twilio/whatsapp/status"
    fields = {"MessageSid": sid, "MessageStatus": "delivered", "ErrorCode": ""}
    signature = _twilio_signature(TOKEN, url, fields)

    class FakeDb:
        rows = []
        def add(self, row): self.rows.append(row)
        def commit(self): pass
        def rollback(self): pass
        def scalar(self, query):
            return next((1 for row in self.rows
                if row.new_value.get("message") == "delivery_status"
                and row.new_value.get("message_sid") == sid
                and row.new_value.get("status") == "delivered"), None)

    db = FakeDb()
    async def form(): return FormData(list(fields.items()))
    request = SimpleNamespace(headers={"content-type":"application/x-www-form-urlencoded",
        "X-Twilio-Signature":signature}, scope={"query_string":b""},
        url=SimpleNamespace(path="/api/v1/webhooks/twilio/whatsapp/status"),
        body=lambda: asyncio.sleep(0, result=b""), form=form)
    response = asyncio.run(twilio_routes.message_status(request, db))
    assert response.status_code == 204
    assert db.rows[0].new_value["status"] == "delivered"
    assert db.rows[0].new_value["message_sid"] == sid
    assert "ErrorCode" not in db.rows[0].new_value
    duplicate = asyncio.run(twilio_routes.message_status(request, db))
    assert duplicate.status_code == 204
    assert len(db.rows) == 1


def test_send_sandbox_message_uses_fixed_test_copy_and_status_callback(monkeypatch):
    cfg = staging_settings()
    captured = {}

    class FakeResponse:
        status_code = 201

        def json(self):
            return {"sid": "SM" + "4" * 32, "status": "queued"}

    class FakeClient:
        def __init__(self, **kwargs):
            captured["timeout"] = kwargs["timeout"]
            captured["follow_redirects"] = kwargs["follow_redirects"]

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def post(self, url, **kwargs):
            captured["url"] = url
            captured.update(kwargs)
            return FakeResponse()

    monkeypatch.setattr("app.twilio_whatsapp.httpx.AsyncClient", FakeClient)
    result = asyncio.run(send_sandbox_message(cfg, RECIPIENT))
    assert result["status"] == "queued"
    assert captured["url"].startswith("https://api.twilio.com/2010-04-01/Accounts/")
    assert captured["data"]["From"] == SANDBOX_FROM
    assert captured["data"]["To"] == "whatsapp:" + RECIPIENT
    assert captured["data"]["StatusCallback"].endswith("/api/v1/webhooks/twilio/whatsapp/status")
    assert captured["data"]["Body"] == "CIME STAGING : ceci est un message de vérification WhatsApp Sandbox."
    assert captured["follow_redirects"] is False


def test_send_sandbox_message_rejects_unapproved_recipient_before_network():
    cfg = staging_settings()
    with pytest.raises(Exception) as exc:
        asyncio.run(send_sandbox_message(cfg, "+22670999999"))
    assert getattr(exc.value, "status_code", None) == 403


def test_sandbox_send_route_requires_admin_permission(client):
    response = client.post("/api/v1/admin/integrations/twilio-whatsapp/test-message",
                           json={"recipient": RECIPIENT})
    assert response.status_code == 403
