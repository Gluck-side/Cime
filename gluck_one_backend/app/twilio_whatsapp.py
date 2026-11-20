"""Staging-only WhatsApp Sandbox helpers for Twilio."""

import base64
import hashlib
import hmac
import logging
import re
from collections.abc import Mapping
from urllib.parse import quote

import httpx
from fastapi import HTTPException, Request
from app.config import Settings

logger = logging.getLogger("cime.twilio_whatsapp")

SANDBOX_FROM = "whatsapp:+14155238886"
TWILIO_MESSAGES_URL = "https://api.twilio.com/2010-04-01/Accounts/{account_sid}/Messages.json"
INBOUND_REPLY = "CIME STAGING : votre message de test a bien été reçu."
TEST_MESSAGE = "CIME STAGING : ceci est un message de vérification WhatsApp Sandbox."


def configured(cfg: Settings) -> bool:
    return bool(cfg.app_env.lower() == "staging"
        and cfg.twilio_account_sid
        and cfg.twilio_auth_token
        and cfg.twilio_auth_token.get_secret_value().strip()
        and cfg.twilio_whatsapp_from == SANDBOX_FROM
        and cfg.twilio_webhook_base_url
        and cfg.twilio_whatsapp_allowed_recipients)


def recipient_allowed(cfg: Settings, number: str) -> bool:
    return number in cfg.twilio_whatsapp_allowed_recipients


def _twilio_signature(token: str, url: str, params: Mapping[str, object]) -> str:
    """Build Twilio's documented HMAC-SHA1 signature over URL and sorted form fields."""
    content = url
    for key in sorted(params):
        value = params[key]
        values = value if isinstance(value, (list, tuple)) else [value]
        for item in sorted(str(entry) for entry in values):
            content += key + item
    digest = hmac.new(token.encode("utf-8"), content.encode("utf-8"), hashlib.sha1).digest()
    return base64.b64encode(digest).decode("ascii")


def validate_twilio_signature(token: str, url: str, params: Mapping[str, object],
                               signature: str | None) -> bool:
    if not signature:
        return False
    expected = _twilio_signature(token, url, params)
    return hmac.compare_digest(expected, signature)


async def verified_form(request: Request, cfg: Settings) -> dict[str, str]:
    if not configured(cfg):
        raise HTTPException(503, "L’intégration WhatsApp Sandbox n’est pas configurée en STAGING.")
    if request.headers.get("content-type", "").split(";", 1)[0].strip().lower() != "application/x-www-form-urlencoded":
        raise HTTPException(415, "Format de webhook Twilio non pris en charge.")
    content_length = request.headers.get("content-length")
    if content_length and content_length.isdigit() and int(content_length) > 65536:
        raise HTTPException(413, "Webhook Twilio trop volumineux.")
    if len(await request.body()) > 65536:
        raise HTTPException(413, "Webhook Twilio trop volumineux.")
    form = await request.form()
    params: dict[str, list[str]] = {}
    for key, value in form.multi_items():
        params.setdefault(str(key), []).append(str(value))
    raw_query = request.scope.get("query_string", b"")
    query = raw_query.decode("latin-1")
    url = cfg.twilio_webhook_base_url + request.url.path
    if query:
        url += "?" + query
    token = cfg.twilio_auth_token.get_secret_value()
    if not validate_twilio_signature(token, url, params,
                                     request.headers.get("X-Twilio-Signature")):
        raise HTTPException(403, "Signature Twilio invalide.")
    return {key: values[-1] for key, values in params.items()}


async def send_sandbox_message(cfg: Settings, recipient: str) -> dict[str, str]:
    if not configured(cfg):
        raise HTTPException(503, "L’intégration WhatsApp Sandbox n’est pas configurée en STAGING.")
    if not recipient_allowed(cfg, recipient):
        raise HTTPException(403, "Ce destinataire n’est pas autorisé pour les essais Sandbox.")
    account_sid = cfg.twilio_account_sid
    if account_sid is None or cfg.twilio_auth_token is None:
        raise HTTPException(503, "La configuration du compte Twilio est incomplète.")
    callback = cfg.twilio_webhook_base_url + "/api/v1/webhooks/twilio/whatsapp/status"
    endpoint = TWILIO_MESSAGES_URL.format(account_sid=quote(account_sid, safe=""))
    try:
        async with httpx.AsyncClient(timeout=10, follow_redirects=False) as client:
            response = await client.post(endpoint,
                auth=(account_sid, cfg.twilio_auth_token.get_secret_value()),
                data={"From": SANDBOX_FROM, "To": "whatsapp:" + recipient,
                      "Body": TEST_MESSAGE, "StatusCallback": callback})
    except httpx.HTTPError as exc:
        logger.warning("twilio_whatsapp_send_transport_error type=%s", type(exc).__name__)
        raise HTTPException(502, "Twilio Sandbox est temporairement injoignable.") from exc
    if response.status_code not in (200, 201):
        # Do not relay Twilio's response body: it may contain account or recipient details.
        provider_code = "unknown"
        try:
            candidate = response.json().get("code")
            if isinstance(candidate, (str, int)) and str(candidate).isdigit():
                provider_code = str(candidate)[:8]
        except (ValueError, AttributeError):
            pass
        logger.warning("twilio_whatsapp_send_rejected http_status=%s provider_code=%s",
                       response.status_code, provider_code)
        raise HTTPException(502, "Twilio Sandbox a refusé le message de test.")
    try:
        result = response.json()
    except ValueError as exc:
        raise HTTPException(502, "Réponse Twilio Sandbox invalide.") from exc
    sid = result.get("sid") if isinstance(result, dict) else None
    status = result.get("status") if isinstance(result, dict) else None
    known_statuses = {"accepted", "scheduled", "queued", "sending", "sent",
                      "failed", "delivered", "undelivered", "read", "canceled"}
    if (not isinstance(sid, str) or not re.fullmatch(r"SM[0-9a-fA-F]{32}", sid)
            or status not in known_statuses):
        raise HTTPException(502, "La réponse Twilio Sandbox ne contient pas d’état de message valide.")
    return {"message_sid": sid, "status": status}
