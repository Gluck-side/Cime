import hashlib
import hmac
import json
from decimal import Decimal, InvalidOperation
from urllib.parse import urlparse

import httpx

from app.config import settings


class YengaPayError(RuntimeError):
    pass


class YengaPayTransportError(YengaPayError):
    """The request outcome is unknown because the provider could not be reached."""


def amount_matches(value: object, expected: int) -> bool:
    if isinstance(value, bool):
        return False
    try:
        amount = Decimal(str(value))
    except (InvalidOperation, TypeError, ValueError):
        return False
    return amount.is_finite() and amount == Decimal(expected)


def verify_webhook_signature(raw_body: bytes, signature: str | None, secret: str,
                             payload: object | None = None) -> bool:
    if not signature:
        return False
    key = secret.encode("utf-8")
    received = signature.strip()
    raw_digest = hmac.new(key, raw_body, hashlib.sha256).hexdigest()
    if hmac.compare_digest(raw_digest, received):
        return True
    if payload is None:
        return False
    # YengaPay's webhook guide signs JSON.stringify(parsedBody), not necessarily
    # the exact whitespace-preserving HTTP bytes. Compact UTF-8 JSON matches
    # JavaScript JSON.stringify for the documented string/integer payload.
    canonical = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    canonical_digest = hmac.new(key, canonical, hashlib.sha256).hexdigest()
    return hmac.compare_digest(canonical_digest, received)


def valid_checkout_url(value: str) -> bool:
    parsed = urlparse(value)
    return parsed.scheme == "https" and parsed.hostname == "checkout.yengapay.com"


async def create_payment_intent(reference: str, amount: int, title: str) -> dict:
    cfg = settings()
    if not all((cfg.yengapay_api_key, cfg.yengapay_organization_id, cfg.yengapay_project_id)):
        raise YengaPayError("YengaPay n’est pas configuré.")
    endpoint = (f"{cfg.yengapay_base_url.rstrip('/')}/groups/"
        f"{cfg.yengapay_organization_id}/payment-intent/{cfg.yengapay_project_id}")
    headers = {"x-api-key": cfg.yengapay_api_key.get_secret_value(),
        "Content-Type": "application/json"}
    body = {"paymentAmount": amount, "reference": reference,
        "articles": [{"title": title, "description": "Abonnement GLUCK ONE", "price": amount}]}
    try:
        async with httpx.AsyncClient(timeout=15) as client:
            response = await client.post(endpoint, headers=headers, json=body)
    except httpx.HTTPError as exc:
        raise YengaPayTransportError(
            "YengaPay n’a pas confirmé la réception de la requête; son état doit être rapproché.") from exc
    if response.status_code not in (200, 201):
        raise YengaPayError(f"YengaPay a répondu HTTP {response.status_code}.")
    result = response.json()
    checkout = result.get("checkoutPageUrlWithPaymentToken")
    if not isinstance(checkout, str) or not valid_checkout_url(checkout):
        raise YengaPayError("YengaPay n’a pas renvoyé une URL de checkout autorisée.")
    if not amount_matches(result.get("paymentAmount", -1), amount) or result.get("currency") != "XOF":
        raise YengaPayError("Le montant ou la devise renvoyés par YengaPay ne correspondent pas.")
    if not result.get("id"):
        raise YengaPayError("YengaPay n’a pas renvoyé d’identifiant de paiement.")
    return {"id": str(result["id"]), "checkout_url": checkout,
        "amount": amount, "currency": "XOF", "status": str(result.get("status", "PENDING"))}
