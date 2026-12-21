"""PayDunya checkout adapter with Live support gated off by default."""

import hashlib
import hmac
import re
import secrets
from decimal import Decimal, InvalidOperation
from urllib.parse import quote, urlparse

import httpx

from app.config import settings


SANDBOX_API = "https://app.paydunya.com/sandbox-api/v1"
LIVE_API = "https://app.paydunya.com/api/v1"
_TOKEN_RE = re.compile(r"^[A-Za-z0-9_-]{4,120}$")


class PayDunyaError(RuntimeError):
    """A provider response could not be accepted safely."""


class PayDunyaTransportError(PayDunyaError):
    """The request outcome is unknown because PayDunya could not be reached."""


def amount_matches(value: object, expected: int) -> bool:
    if isinstance(value, bool):
        return False
    try:
        parsed = Decimal(str(value))
    except (InvalidOperation, TypeError, ValueError):
        return False
    return parsed.is_finite() and parsed == Decimal(expected)


def _api_base(mode: str) -> str:
    if mode == "test":
        return SANDBOX_API
    if mode == "live":
        return LIVE_API
    raise PayDunyaError("L’environnement PayDunya configuré n’est pas pris en charge.")


def _configured_headers(cfg=None) -> dict[str, str]:
    cfg = cfg or settings()
    if cfg.paydunya_currency != "XOF":
        raise PayDunyaError("Confirmez la devise XOF du compte PayDunya avec l’administrateur.")
    if not all((cfg.paydunya_master_key and cfg.paydunya_master_key.get_secret_value().strip(),
                cfg.paydunya_private_key and cfg.paydunya_private_key.get_secret_value().strip(),
                cfg.paydunya_token and cfg.paydunya_token.get_secret_value().strip())):
        environment = "Sandbox" if cfg.paydunya_mode == "test" else "Live"
        raise PayDunyaError(f"Les clés PayDunya {environment} ne sont pas configurées côté serveur.")
    return {
        "Content-Type": "application/json",
        "PAYDUNYA-MASTER-KEY": cfg.paydunya_master_key.get_secret_value(),
        "PAYDUNYA-PRIVATE-KEY": cfg.paydunya_private_key.get_secret_value(),
        "PAYDUNYA-TOKEN": cfg.paydunya_token.get_secret_value(),
    }


async def check_sandbox_connection(cfg=None) -> dict[str, str]:
    """Verify Sandbox reachability with a read-only lookup for a random fake token.

    This deliberately refuses Live mode and never creates or confirms a real invoice.
    A successful response proves only that the Sandbox endpoint responded to the
    read-only lookup; the synthetic token does not validate merchant credentials.
    """
    cfg = cfg or settings()
    if cfg.app_env.lower() == "production" or cfg.paydunya_mode != "test":
        return {"status": "degraded",
                "message": "Le contrôle PayDunya est limité au Sandbox hors Production."}
    headers = _configured_headers(cfg)
    probe_token = "test_" + secrets.token_urlsafe(24)
    try:
        async with httpx.AsyncClient(timeout=8, follow_redirects=False) as client:
            response = await client.get(
                f"{SANDBOX_API}/checkout-invoice/confirm/{quote(probe_token, safe='')}",
                headers=headers)
    except httpx.HTTPError as exc:
        raise PayDunyaTransportError("Le point de vérification Sandbox PayDunya n’est pas joignable.") from exc
    if response.status_code in (401, 403):
        return {"status": "degraded",
                "message": "PayDunya Sandbox répond, mais refuse les identifiants configurés."}
    if response.status_code != 200:
        return {"status": "unavailable",
                "message": f"PayDunya Sandbox a répondu HTTP {response.status_code} au contrôle sans écriture."}
    try:
        data = response.json()
    except ValueError:
        return {"status": "degraded",
                "message": "PayDunya Sandbox répond, mais sa réponse n’est pas un JSON valide."}
    if not isinstance(data, dict):
        return {"status": "degraded",
                "message": "PayDunya Sandbox répond avec un format de réponse inattendu."}
    # A nonexistent synthetic invoice is expected. Do not expose its response body.
    return {"status": "connection_verified",
            "message": "PayDunya Sandbox a répondu à une lecture avec un jeton synthétique; aucune facture ni aucun paiement n’a été créé."}


def valid_checkout_url(value: str, mode: str = "test",
                       expected_token: str | None = None) -> bool:
    try:
        parsed = urlparse(value)
        port = parsed.port
    except (TypeError, ValueError):
        return False
    path_prefix = ("/sandbox-checkout/invoice/" if mode == "test"
                   else "/checkout/invoice/" if mode == "live" else None)
    if path_prefix is None:
        return False
    token = parsed.path.removeprefix(path_prefix)
    return (parsed.scheme == "https" and parsed.hostname == "app.paydunya.com"
            and port in (None, 443) and not parsed.username and not parsed.password
            and not parsed.query and not parsed.fragment
            and _TOKEN_RE.fullmatch(token) is not None
            and (expected_token is None or token == expected_token))


def verify_ipn_hash(received_hash: object, master_key: str) -> bool:
    if not isinstance(received_hash, str) or not received_hash:
        return False
    expected = hashlib.sha512(master_key.encode("utf-8")).hexdigest()
    return hmac.compare_digest(expected, received_hash.strip().lower())


async def create_invoice(*, reference: str, workspace_id: str, plan_code: str,
                         months: int, amount: int, description: str) -> dict[str, str]:
    cfg = settings()
    headers = _configured_headers(cfg)
    invoice: dict = {
        "total_amount": amount,
        "description": description,
    }
    payload: dict = {
        "invoice": invoice,
        "store": {"name": cfg.paydunya_store_name},
        "custom_data": {
            "gluck_reference": reference,
            "gluck_workspace_id": workspace_id,
            "gluck_plan_code": plan_code,
            "gluck_months": months,
            "gluck_currency": cfg.paydunya_currency,
        },
    }
    actions = {}
    for key, value in (("callback_url", cfg.paydunya_callback_url),
                       ("return_url", cfg.paydunya_return_url),
                       ("cancel_url", cfg.paydunya_cancel_url)):
        if value:
            parsed = urlparse(value)
            if parsed.scheme != "https" or not parsed.hostname:
                raise PayDunyaError(f"PAYDUNYA_{key.upper()} doit être une URL HTTPS publique.")
            actions[key] = value
    if actions:
        payload["actions"] = actions
    try:
        async with httpx.AsyncClient(timeout=20) as client:
            response = await client.post(
                f"{_api_base(cfg.paydunya_mode)}/checkout-invoice/create",
                headers=headers, json=payload)
    except httpx.HTTPError as exc:
        raise PayDunyaTransportError(
            "PayDunya n’a pas confirmé la création de la facture; rapprochez la référence avant de recommencer.") from exc
    if response.status_code not in (200, 201):
        raise PayDunyaError(f"PayDunya a répondu HTTP {response.status_code} à la création de facture.")
    try:
        data = response.json()
    except ValueError as exc:
        raise PayDunyaError("La réponse PayDunya n’est pas un JSON valide.") from exc
    token = data.get("token")
    checkout_url = data.get("response_text")
    if data.get("response_code") != "00" or not isinstance(token, str) or not _TOKEN_RE.fullmatch(token):
        raise PayDunyaError("PayDunya n’a pas confirmé la création de facture.")
    if not isinstance(checkout_url, str) or not valid_checkout_url(
            checkout_url, cfg.paydunya_mode, token):
        raise PayDunyaError("PayDunya n’a pas renvoyé une URL de paiement autorisée.")
    return {"token": token, "checkout_url": checkout_url}


async def confirm_invoice(token: str) -> dict:
    if not isinstance(token, str) or not _TOKEN_RE.fullmatch(token):
        raise PayDunyaError("Le token de facture PayDunya est invalide.")
    cfg = settings()
    headers = _configured_headers(cfg)
    try:
        async with httpx.AsyncClient(timeout=20) as client:
            response = await client.get(
                f"{_api_base(cfg.paydunya_mode)}/checkout-invoice/confirm/{quote(token, safe='')}",
                headers=headers)
    except httpx.HTTPError as exc:
        raise PayDunyaTransportError(
            "PayDunya n’a pas pu confirmer le statut; le paiement reste en attente.") from exc
    if response.status_code != 200:
        raise PayDunyaError(f"PayDunya a répondu HTTP {response.status_code} à la vérification du statut.")
    try:
        data = response.json()
    except ValueError as exc:
        raise PayDunyaError("La réponse de statut PayDunya n’est pas un JSON valide.") from exc
    if not isinstance(data, dict) or data.get("response_code") != "00":
        raise PayDunyaError("PayDunya n’a pas confirmé la facture demandée.")
    response_mode = data.get("mode")
    if response_mode is not None and str(response_mode).strip().lower() != cfg.paydunya_mode:
        raise PayDunyaError("Le mode de la facture confirmée ne correspond pas à l’environnement PayDunya actif.")
    if cfg.paydunya_mode == "live" and response_mode is None:
        raise PayDunyaError("PayDunya n’a pas précisé le mode Live de la facture confirmée.")
    if not cfg.paydunya_master_key or not verify_ipn_hash(
            data.get("hash"), cfg.paydunya_master_key.get_secret_value()):
        raise PayDunyaError("La réponse de confirmation PayDunya n’a pas une empreinte valide.")
    invoice = data.get("invoice")
    response_currency = (invoice.get("currency") if isinstance(invoice, dict) else None)
    response_currency = response_currency or data.get("currency")
    if response_currency is not None and str(response_currency).upper() != "XOF":
        raise PayDunyaError("La devise confirmée par PayDunya n’est pas XOF.")
    return data
