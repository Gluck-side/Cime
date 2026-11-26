import html
import json
import uuid
from datetime import datetime, timezone
from urllib.parse import parse_qs, urlparse

from fastapi import APIRouter, Depends, Form, Header, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.config import settings
from app.db import get_db
from app.models import (AdminAuditLog, PaymentStatus, Profile, Subscription,
                        PaymentProviderSetting, PlatformSetting, SubscriptionPayment,
                        SubscriptionPlan, SubscriptionStatus, Workspace)
from app.plans import (DEFAULT_PLANS, effective_plan, plan_snapshot,
                       plan_is_purchasable, price_for_duration,
                       state_for_user, state_for_workspace)
from app.schemas import PaymentIntentRequest
from app.workspace_routes import (ActiveWorkspace, require_workspace_permission)
from app.paydunya import (PayDunyaError, PayDunyaTransportError,
                          amount_matches as paydunya_amount_matches,
                          confirm_invoice, create_invoice, verify_ipn_hash)
from app.yengapay import (YengaPayError, YengaPayTransportError, amount_matches,
                          create_payment_intent, verify_webhook_signature)

router = APIRouter(prefix="/api/v1", tags=["paiements"])


_MANUAL_METHODS_KEY = "manual_payment_methods"
_MANUAL_CHECKOUT_KEY = "manual_payment_checkout_enabled"
_MANUAL_METHOD_LABELS = {
    "orange_money": "Orange Money",
    "moov_money": "Moov Money",
    "telecel_money": "Telecel Money",
    "wave": "Wave",
}


def _manual_checkout_settings(db: Session) -> tuple[bool, dict]:
    enabled_row = db.get(PlatformSetting, _MANUAL_CHECKOUT_KEY)
    enabled = bool(enabled_row and enabled_row.value.strip().lower() == "true")
    methods = {key: {"enabled": False, "number": "", "holder_name": "",
        "instructions": "", "account_reference": None}
        for key in _MANUAL_METHOD_LABELS}
    row = db.get(PlatformSetting, _MANUAL_METHODS_KEY)
    if row is not None:
        try:
            configured = json.loads(row.value)
        except (TypeError, ValueError):
            configured = {}
        if isinstance(configured, dict):
            for key, value in configured.items():
                if key in methods and isinstance(value, dict):
                    methods[key] = {**methods[key], **value}
    return enabled, methods


def _manual_page(body: str, status_code: int = 200) -> HTMLResponse:
    return HTMLResponse(body, status_code=status_code, headers={
        "Cache-Control": "no-store, max-age=0",
        "Referrer-Policy": "no-referrer",
        "X-Content-Type-Options": "nosniff",
        "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
    })


def _manual_checkout_html(payment: SubscriptionPayment, portal_reference: str,
                          methods: dict, status: str | None = None,
                          status_code: int = 200) -> HTMLResponse:
    title = "Paiement Mobile Money CIME"
    amount = f"{payment.amount:,}".replace(",", " ")
    plan = html.escape(payment.plan_code or "Abonnement")
    portal = html.escape(portal_reference, quote=True)
    if status is not None:
        message = {
            "verified": "Votre paiement a été accepté après vérification administrative. L’abonnement est actif.",
            "rejected": "La déclaration a été rejetée. Contactez l’assistance CIME si vous souhaitez une vérification.",
        }.get(status, "Votre déclaration a été reçue. L’équipe CIME vérifie le dépôt avant d’activer l’abonnement.")
        return _manual_page(f"""<!doctype html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{title}</title><style>body{{font:16px system-ui,sans-serif;background:#f3f7f4;color:#173b2c;margin:0;padding:24px}}main{{max-width:620px;margin:8vh auto;background:white;padding:28px;border-radius:18px;box-shadow:0 8px 35px #173b2c16}}.badge{{display:inline-block;padding:7px 12px;border-radius:20px;background:#e8f4eb;color:#176044;font-weight:700}}p{{line-height:1.6}}</style><main><span class="badge">CIME · {html.escape(status.upper())}</span><h1>Suivi de votre paiement</h1><p>{html.escape(message)}</p><p>Formule {plan} · {amount} FCFA</p><p>Référence de déclaration : <strong>{html.escape(payment.reference)}</strong></p><p>Vous pouvez fermer cette page et actualiser l’écran Abonnement dans CIME.</p></main></html>""", status_code)
    active = [(code, value) for code, value in methods.items()
        if value.get("enabled") is True and value.get("number")
        and value.get("holder_name") and value.get("instructions")]
    if not active:
        return _manual_page(f"""<!doctype html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{title}</title><main><h1>Paiement indisponible</h1><p>Aucun opérateur Mobile Money n’est actuellement configuré. Revenez plus tard ou contactez CIME.</p></main></html>""", 503)
    options = []
    for index, (code, value) in enumerate(active):
        label = html.escape(_MANUAL_METHOD_LABELS[code])
        number = html.escape(str(value["number"]))
        holder = html.escape(str(value["holder_name"]))
        instructions = html.escape(str(value["instructions"]))
        account = value.get("account_reference")
        account_markup = f"<p><strong>Référence du compte :</strong> {html.escape(str(account))}</p>" if account else ""
        options.append(f"""<label class="operator"><input type="radio" name="payment_method" value="{code}" {"checked" if index == 0 else ""} required><span><strong>{label}</strong><small>À payer à {holder}</small></span></label><div class="details"><p><strong>Numéro :</strong> <span>{number}</span></p>{account_markup}<p>{instructions}</p></div>""")
    form = f"""<form method="post" action="/api/v1/subscription/payments/{portal}/manual-declaration"><fieldset><legend>Choisissez votre opérateur</legend>{''.join(options)}</fieldset><label class="field">Référence de la transaction Mobile Money<input name="transaction_reference" autocomplete="off" minlength="4" maxlength="120" required></label><button type="submit">Envoyer ma déclaration</button></form>"""
    return _manual_page(f"""<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{title}</title><style>*{{box-sizing:border-box}}body{{font:16px system-ui,-apple-system,sans-serif;background:#f3f7f4;color:#173b2c;margin:0;padding:20px}}main{{max-width:680px;margin:5vh auto;background:white;padding:clamp(20px,5vw,34px);border-radius:18px;box-shadow:0 8px 35px #173b2c16}}h1{{margin:.5rem 0}}p{{line-height:1.55}}.amount{{font-size:1.35rem;font-weight:800;color:#176044}}.notice{{padding:12px;border-radius:10px;background:#fff5da;color:#634f19}}fieldset{{border:0;padding:0;margin:25px 0}}legend{{font-weight:750;margin-bottom:10px}}.operator{{display:flex;gap:12px;align-items:center;border:1px solid #dce8df;border-radius:12px;padding:14px;margin:10px 0 0;cursor:pointer}}.operator input{{width:20px;height:20px;accent-color:#176044}}.operator small{{display:block;color:#607469;margin-top:3px}}.details{{margin:0 0 12px 33px;padding:0 12px 8px;border-left:2px solid #dce8df}}.details p{{margin:7px 0}}.field{{display:block;font-weight:700;margin:20px 0}}input[name=transaction_reference]{{display:block;width:100%;padding:13px;border:1px solid #b9cbbf;border-radius:9px;margin-top:8px;font:inherit}}button{{background:#176044;color:white;font:700 16px system-ui,sans-serif;border:0;border-radius:10px;padding:14px 20px;width:100%;cursor:pointer}}.foot{{font-size:13px;color:#607469;margin-top:22px}}</style></head><body><main><p class="notice">Le dépôt est vérifié manuellement. Votre abonnement ne sera activé qu’après confirmation de la réception effective des fonds.</p><h1>Payer votre abonnement</h1><p>Formule {plan} · {payment.months} mois</p><p class="amount">{amount} FCFA</p>{form}<p class="foot">Ne communiquez jamais votre code secret Mobile Money. Le numéro et le nom ci-dessus sont les coordonnées de réception configurées par CIME.</p></main></body></html>""")


def _start_manual_checkout(payload: PaymentIntentRequest, profile: Profile,
                           workspace: ActiveWorkspace, db: Session) -> dict:
    workspace_row = db.scalar(select(Workspace).where(
        Workspace.id == workspace.id).with_for_update())
    plan_row = db.scalar(select(SubscriptionPlan).where(
        SubscriptionPlan.code == payload.plan_code).with_for_update())
    plan = effective_plan(payload.plan_code, db)
    if workspace_row is None:
        raise HTTPException(404, "Compte introuvable.")
    if plan is None or not plan_is_purchasable(plan_row):
        raise HTTPException(404, "Formule indisponible.")
    state = state_for_workspace(workspace.id, db)
    if state.status in ("active", "grace_period") and state.plan.code != payload.plan_code:
        raise HTTPException(409, {"code": "plan_change_policy_unconfigured",
            "message": "Les règles de changement de formule en cours d’abonnement ne sont pas encore définies."})
    try:
        amount = price_for_duration(plan, payload.months)
    except ValueError as exc:
        raise HTTPException(422, "La durée doit correspondre à une période complète de la formule.") from exc
    if amount < 1:
        raise HTTPException(422, "Montant de paiement invalide.")
    existing = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.workspace_id == workspace.id,
        SubscriptionPayment.plan_code == payload.plan_code,
        SubscriptionPayment.months == payload.months,
        SubscriptionPayment.status == PaymentStatus.pending)
        .order_by(SubscriptionPayment.created_at.desc()).limit(1).with_for_update())
    if existing:
        if existing.payment_method == "manual_checkout":
            return {"reference": existing.reference, "provider": "cime_manual",
                "amount": existing.amount, "currency": "XOF", "status": "PENDING",
                "checkout_url": f"/api/v1/subscription/payments/{existing.reference}/checkout",
                "reused": True}
        raise HTTPException(409, {"code": "payment_reconciliation_required",
            "message": "Un paiement précédent est encore en attente. Vérifiez son statut avant d’en créer un autre.",
            "reference": existing.reference, "previous_provider": existing.payment_method})
    reference = f"GLUCK-{uuid.uuid4()}"
    payment = SubscriptionPayment(user_id=workspace.owner_user_id,
        created_by=profile.id, workspace_id=workspace.id, amount=amount,
        payment_method="manual_checkout", reference=reference,
        plan_code=payload.plan_code, months=payload.months,
        unit_price=amount // (payload.months // plan.period_months),
        plan_snapshot=plan_snapshot(plan), status=PaymentStatus.pending,
        checkout_url=f"/api/v1/subscription/payments/{reference}/checkout")
    db.add(payment)
    db.commit()
    return {"reference": reference, "provider": "cime_manual",
        "amount": amount, "currency": "XOF", "status": "PENDING",
        "checkout_url": payment.checkout_url}


@router.post("/subscription/payment-intents")
async def start_subscription_payment(payload: PaymentIntentRequest,
                                     profile: CurrentProfile,
                                     workspace: ActiveWorkspace,
                                     db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "subscriptions.manage")
    provider_setting = db.get(PaymentProviderSetting, 1)
    cfg = settings()
    manual_checkout_enabled, manual_methods = _manual_checkout_settings(db)
    if manual_checkout_enabled:
        if not any(value.get("enabled") is True and value.get("number")
                and value.get("holder_name") and value.get("instructions")
                for value in manual_methods.values()):
            raise HTTPException(503, {"code": "manual_checkout_unconfigured",
                "message": "Aucun opérateur Mobile Money n’est configuré."})
        return _start_manual_checkout(payload, profile, workspace, db)
    if provider_setting is not None and not provider_setting.enabled:
        raise HTTPException(503, {"code": "payment_provider_disabled",
            "message": "Les nouveaux paiements PayDunya sont temporairement désactivés. Aucune facture n’a été créée."})
    if cfg.app_env.lower() == "production":
        if cfg.paydunya_mode != "live" or not cfg.paydunya_live_enabled:
            raise HTTPException(503, {"code": "live_payments_not_configured",
                "message": "Les paiements restent désactivés en production tant que le mode Live n’est pas explicitement configuré."})
        if provider_setting is None:
            raise HTTPException(503, {"code": "payment_provider_disabled",
                "message": "Le Super Administrateur doit activer séparément PayDunya Live pour les nouvelles demandes."})
        last_toggle = db.scalar(select(AdminAuditLog).where(
            AdminAuditLog.action == "payment_provider.new_payments_toggled",
            AdminAuditLog.target_id == "paydunya",
        ).order_by(AdminAuditLog.created_at.desc(), AdminAuditLog.id.desc()).limit(1))
        toggle_value = last_toggle.new_value if last_toggle is not None else None
        if not (isinstance(toggle_value, dict)
                and toggle_value.get("environment") == "live"
                and toggle_value.get("enabled_for_new_payments") is True):
            raise HTTPException(503, {"code": "payment_provider_disabled",
                "message": "Une activation explicite de PayDunya Live par le Super Administrateur est requise."})
    elif cfg.paydunya_mode != "test" or cfg.paydunya_live_enabled:
        raise HTTPException(503, {"code": "live_payments_production_only",
            "message": "PayDunya Live n’est autorisé qu’en production; aucune facture n’a été créée."})
    workspace_row = db.scalar(select(Workspace).where(
        Workspace.id == workspace.id).with_for_update())
    if workspace_row is None:
        raise HTTPException(404, "Compte introuvable.")
    plan_row = db.scalar(select(SubscriptionPlan).where(
        SubscriptionPlan.code == payload.plan_code).with_for_update())
    plan = effective_plan(payload.plan_code, db)
    if plan is None or not plan_is_purchasable(plan_row):
        raise HTTPException(404, "Formule indisponible.")
    state = state_for_workspace(workspace.id, db)
    if state.status in ("active", "grace_period") and state.plan.code != payload.plan_code:
        raise HTTPException(409, {"code": "plan_change_policy_unconfigured",
            "message": "Les règles de changement de formule en cours d’abonnement ne sont pas encore définies."})
    try:
        amount = price_for_duration(plan, payload.months)
    except ValueError as exc:
        raise HTTPException(422, "La durée doit correspondre à une période complète de la formule.") from exc
    if amount < 100:
        raise HTTPException(422, "Le paiement automatique nécessite un montant d’au moins 100 FCFA.")
    existing = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.workspace_id == workspace.id,
        SubscriptionPayment.payment_method == "paydunya",
        SubscriptionPayment.plan_code == payload.plan_code,
        SubscriptionPayment.months == payload.months,
        SubscriptionPayment.status == PaymentStatus.pending)
        .order_by(SubscriptionPayment.created_at.desc()).limit(1).with_for_update())
    if existing:
        if existing.provider_payment_id and existing.checkout_url:
            return {"reference": existing.reference,
                "provider_payment_id": existing.provider_payment_id,
                "amount": existing.amount, "currency": "XOF", "status": "PENDING",
                "checkout_url": f"/api/v1/subscription/payments/{existing.reference}/checkout", "reused": True}
        raise HTTPException(409, {"code": "payment_reconciliation_required",
            "message": "Une demande PayDunya précédente est en cours de rapprochement; ne créez pas une seconde facture.",
            "reference": existing.reference})
    reference = f"GLUCK-{uuid.uuid4()}"
    payment = SubscriptionPayment(user_id=workspace.owner_user_id,
        created_by=profile.id, workspace_id=workspace.id, amount=amount,
        payment_method="paydunya", reference=reference, plan_code=payload.plan_code,
        months=payload.months,
        unit_price=amount // (payload.months // plan.period_months),
        plan_snapshot=plan_snapshot(plan), status=PaymentStatus.pending)
    db.add(payment)
    db.commit()
    try:
        result = await create_invoice(reference=reference,
            workspace_id=str(workspace.id), plan_code=payload.plan_code,
            months=payload.months, amount=amount,
            description=f"Abonnement CIME {payload.plan_code}")
    except PayDunyaTransportError as exc:
        raise HTTPException(503, {"code": "payment_status_unknown",
            "message": str(exc), "reference": reference}) from exc
    except PayDunyaError as exc:
        payment.status = PaymentStatus.rejected
        db.commit()
        raise HTTPException(503, {"code": "payment_provider_unavailable", "message": str(exc)}) from exc
    payment.provider_payment_id = result["token"]
    payment.checkout_url = result["checkout_url"]
    db.commit()
    return {"reference": reference, "provider_payment_id": result["token"],
        "amount": amount, "currency": "XOF", "status": "PENDING",
        "checkout_url": f"/api/v1/subscription/payments/{reference}/checkout"}


def _apply_paydunya_confirmation(payment: SubscriptionPayment, confirmation: dict,
                                  db: Session) -> dict:
    invoice = confirmation.get("invoice")
    custom = confirmation.get("custom_data")
    if not isinstance(invoice, dict) or not isinstance(custom, dict):
        raise HTTPException(422, "La confirmation PayDunya ne contient pas la facture attendue.")
    expected_custom = {
        "gluck_reference": payment.reference,
        "gluck_workspace_id": str(payment.workspace_id),
        "gluck_plan_code": payment.plan_code,
        "gluck_months": payment.months,
        "gluck_currency": "XOF",
    }
    if any(str(custom.get(key)) != str(value) for key, value in expected_custom.items()):
        raise HTTPException(422, "La référence ou le workspace de la facture PayDunya ne correspond pas.")
    if str(invoice.get("token") or "") != str(payment.provider_payment_id):
        raise HTTPException(422, "Le token de facture PayDunya ne correspond pas à la demande.")
    status = str(confirmation.get("status") or "").lower()
    if status != "completed":
        if status in {"failed", "cancelled", "canceled"}:
            payment.status = PaymentStatus.rejected
            db.commit()
        return {"processed": False, "status": status or "unknown"}
    if not paydunya_amount_matches(invoice.get("total_amount"), payment.amount):
        raise HTTPException(422, "Le montant confirmé par PayDunya ne correspond pas au montant attendu.")
    if payment.status == PaymentStatus.verified:
        return {"processed": True, "duplicate": True, "status": "completed"}
    if payment.status != PaymentStatus.pending or not payment.workspace_id or not payment.plan_code:
        raise HTTPException(409, "La demande PayDunya n’est pas éligible à l’activation.")
    workspace = db.scalar(select(Workspace).where(
        Workspace.id == payment.workspace_id).with_for_update())
    if workspace is None:
        raise HTTPException(409, "L’espace de travail de la demande n’existe plus.")
    plan = db.get(SubscriptionPlan, payment.plan_code)
    if plan is None:
        raise HTTPException(409, "La formule liée à la facture n’existe plus.")
    now = datetime.now(timezone.utc)
    previous = db.scalar(select(Subscription).where(
        Subscription.workspace_id == workspace.id,
        Subscription.status == SubscriptionStatus.active,
        Subscription.started_at <= now)
        .order_by(Subscription.expires_at.desc()).limit(1).with_for_update())
    start = previous.expires_at if previous and previous.expires_at > now else now
    from app.admin import add_months
    subscription = Subscription(user_id=workspace.owner_user_id,
        workspace_id=workspace.id, created_by=payment.created_by,
        plan_code=payment.plan_code, status=SubscriptionStatus.active,
        started_at=start, expires_at=add_months(start, payment.months),
        grace_days=settings().subscription_grace_days,
        plan_snapshot=payment.plan_snapshot or plan_snapshot(
            effective_plan(payment.plan_code, db)))
    db.add(subscription)
    db.flush()
    payment.subscription_id = subscription.id
    payment.status = PaymentStatus.verified
    db.add(AdminAuditLog(actor_id=None, workspace_id=workspace.id,
        action="payment.paydunya_verified", target_id=str(payment.id),
        justification="Statut PayDunya relu côté serveur; facture, empreinte, montant et workspace vérifiés."))
    db.commit()
    return {"processed": True, "status": "completed",
            "subscription_id": str(subscription.id)}


async def _verify_paydunya_payment(payment: SubscriptionPayment, db: Session) -> dict:
    if not payment.provider_payment_id:
        raise HTTPException(409, "La facture PayDunya n’a pas de token à rapprocher.")
    try:
        confirmation = await confirm_invoice(payment.provider_payment_id)
    except PayDunyaTransportError as exc:
        raise HTTPException(503, {"code": "payment_status_unknown",
            "message": str(exc), "reference": payment.reference}) from exc
    except PayDunyaError as exc:
        raise HTTPException(503, {"code": "payment_provider_unavailable",
            "message": str(exc), "reference": payment.reference}) from exc
    return _apply_paydunya_confirmation(payment, confirmation, db)


@router.post("/subscription/payments/{reference}/verify")
async def verify_subscription_payment(reference: str, profile: CurrentProfile,
                                      workspace: ActiveWorkspace,
                                      db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "subscriptions.manage")
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.workspace_id == workspace.id,
        or_(SubscriptionPayment.reference == reference,
            SubscriptionPayment.provider_payment_id == reference)).with_for_update())
    if payment is None:
        raise HTTPException(404, "Demande de paiement introuvable dans cet espace.")
    manual_methods = set(_MANUAL_METHOD_LABELS) | {"manual_checkout"}
    if payment.payment_method in manual_methods:
        if payment.status == PaymentStatus.verified:
            return {"processed": True, "duplicate": True, "status": "completed"}
        if payment.status == PaymentStatus.rejected:
            return {"processed": False, "status": "failed"}
        return {"processed": False, "status": "pending", "manual_review": True}
    if payment.payment_method != "paydunya":
        raise HTTPException(404, "Demande de paiement introuvable dans cet espace.")
    if payment.status == PaymentStatus.verified:
        return {"processed": True, "duplicate": True, "status": "completed"}
    return await _verify_paydunya_payment(payment, db)


@router.get("/subscription/payments/{reference}/checkout", name="subscription_checkout")
def subscription_checkout(reference: str, db: Session = Depends(get_db)):
    payment = db.scalar(select(SubscriptionPayment).where(or_(
        SubscriptionPayment.reference == reference,
        SubscriptionPayment.provider_payment_id == reference)))
    if payment is None:
        raise HTTPException(404, "Lien de paiement indisponible ou expiré.")
    if payment.payment_method == "manual_checkout":
        _, methods = _manual_checkout_settings(db)
        if payment.status != PaymentStatus.pending:
            return _manual_checkout_html(payment, reference, {},
                status=payment.status.value)
        return _manual_checkout_html(payment, reference, methods)
    if payment.payment_method in _MANUAL_METHOD_LABELS:
        return _manual_checkout_html(payment, reference, {},
            status=payment.status.value)
    if payment.payment_method != "paydunya" or payment.status != PaymentStatus.pending or not payment.checkout_url:
        raise HTTPException(404, "Lien de paiement indisponible ou expiré.")
    parsed = urlparse(payment.checkout_url)
    valid = (parsed.scheme == "https" and parsed.hostname == "app.paydunya.com"
             and parsed.port is None and not parsed.username and not parsed.password
             and not parsed.fragment)
    if not valid:
        raise HTTPException(409, "Le lien fournisseur enregistré n’est plus autorisé.")
    return RedirectResponse(payment.checkout_url, status_code=303)


@router.post("/subscription/payments/{reference}/manual-declaration")
def declare_manual_checkout_payment(reference: str,
        payment_method: str = Form(min_length=2, max_length=32),
        transaction_reference: str = Form(min_length=4, max_length=120),
        db: Session = Depends(get_db)):
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == reference,
        SubscriptionPayment.payment_method == "manual_checkout",
        SubscriptionPayment.status == PaymentStatus.pending).with_for_update())
    if payment is None:
        existing = db.scalar(select(SubscriptionPayment).where(
            SubscriptionPayment.provider_payment_id == reference))
        if existing is None or existing.payment_method not in _MANUAL_METHOD_LABELS:
            raise HTTPException(404, "Session de paiement indisponible.")
        return _manual_checkout_html(existing, reference, {},
            status=existing.status.value)
    enabled, methods = _manual_checkout_settings(db)
    method = methods.get(payment_method)
    if not enabled or payment_method not in _MANUAL_METHOD_LABELS:
        raise HTTPException(409, "Le parcours de dépôt direct est désactivé.")
    if not method or method.get("enabled") is not True or not all(
            str(method.get(key) or "").strip()
            for key in ("number", "holder_name", "instructions")):
        raise HTTPException(409, "Cet opérateur n’est plus disponible.")
    customer_reference = transaction_reference.strip()
    if len(customer_reference) < 4 or len(customer_reference) > 120:
        raise HTTPException(422, "La référence de transaction doit contenir de 4 à 120 caractères.")
    if db.scalar(select(SubscriptionPayment.id).where(
            SubscriptionPayment.reference == customer_reference)):
        raise HTTPException(409, {"code": "payment_reference_exists",
            "message": "Cette référence de paiement a déjà été déclarée."})
    original_reference = payment.reference
    payment.provider_payment_id = original_reference
    payment.reference = customer_reference
    payment.payment_method = payment_method
    db.add(AdminAuditLog(actor_id=None, workspace_id=payment.workspace_id,
        action="subscription.payment_declared", target_id=str(payment.id),
        justification="Déclaration Mobile Money reçue depuis la page de paiement CIME.",
        new_value={"payment_method": payment_method,
            "transaction_reference": customer_reference,
            "amount": payment.amount, "currency": "XOF"}))
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, {"code": "payment_reference_exists",
            "message": "Cette référence de paiement a déjà été déclarée."})
    return _manual_checkout_html(payment, original_reference, {},
        status="pending")


@router.post("/webhooks/paydunya")
async def paydunya_webhook(request: Request, db: Session = Depends(get_db)):
    cfg = settings()
    if not cfg.paydunya_master_key or not cfg.paydunya_master_key.get_secret_value().strip():
        raise HTTPException(503, {"code": "webhook_unconfigured",
            "message": "La configuration PayDunya active n’est pas disponible côté serveur."})
    raw = await request.body()
    try:
        form = parse_qs(raw.decode("utf-8"), max_num_fields=20,
                        keep_blank_values=True)
        data_values = form.get("data", [])
        data = json.loads(data_values[0]) if len(data_values) == 1 else None
    except (UnicodeDecodeError, ValueError) as exc:
        raise HTTPException(400, "Notification PayDunya urlencoded invalide.") from exc
    if not isinstance(data, dict):
        raise HTTPException(400, "La notification PayDunya ne contient pas le champ data attendu.")
    if not verify_ipn_hash(data.get("hash"), cfg.paydunya_master_key.get_secret_value()):
        raise HTTPException(401, "Empreinte IPN PayDunya invalide.")
    custom = data.get("custom_data")
    invoice = data.get("invoice")
    if not isinstance(custom, dict) or not isinstance(invoice, dict):
        raise HTTPException(422, "La notification ne contient pas la référence de facture attendue.")
    reference = custom.get("gluck_reference")
    token = invoice.get("token")
    if not isinstance(reference, str) or not isinstance(token, str):
        raise HTTPException(422, "La référence ou le token de facture est absent.")
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == reference,
        SubscriptionPayment.payment_method == "paydunya").with_for_update())
    if payment is None or payment.provider_payment_id != token:
        raise HTTPException(404, "Demande PayDunya en attente introuvable.")
    provider_status = str(data.get("status") or "unknown").strip().lower()[:40]
    db.add(AdminAuditLog(workspace_id=payment.workspace_id, actor_id=None,
        action="payment.paydunya_ipn_received", target_id=str(payment.id),
        justification="Notification PayDunya authentifiée reçue; la confirmation serveur reste requise.",
        new_value={"notification_status": provider_status or "unknown"}))
    if payment.status == PaymentStatus.verified:
        db.commit()
        return {"received": True, "processed": True, "duplicate": True}
    try:
        outcome = await _verify_paydunya_payment(payment, db)
    except HTTPException:
        # Keep the payment row lock through the provider confirmation call, then
        # persist the authenticated callback even when the response is rejected.
        db.commit()
        raise
    if db.in_transaction():
        db.commit()
    return {"received": True, **outcome}


@router.post("/webhooks/yengapay")
async def yengapay_webhook(request: Request,
        x_webhook_hash: str | None = Header(default=None, alias="x-webhook-hash"),
        db: Session = Depends(get_db)):
    cfg = settings()
    if not cfg.yengapay_webhook_secret:
        raise HTTPException(503, {"code": "webhook_unconfigured", "message": "Le secret de webhook YengaPay n’est pas configuré."})
    raw = await request.body()
    try:
        body = json.loads(raw)
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HTTPException(400, "Contenu de notification invalide.") from exc
    if not isinstance(body, dict):
        raise HTTPException(400, "Le corps de notification doit être un objet JSON.")
    if not verify_webhook_signature(raw, x_webhook_hash,
            cfg.yengapay_webhook_secret.get_secret_value(), body):
        raise HTTPException(401, "Signature de notification invalide.")
    event_name = str(body.get("event") or body.get("type") or "").lower()
    payment_status = str(body.get("paymentStatus") or body.get("status") or "").upper()
    # YengaPay's current webhook guide documents a root payload with
    # paymentStatus=DONE; the API reference also describes payment.success.
    if event_name != "payment.success" and payment_status != "DONE":
        return {"received": True, "processed": False, "reason": "événement_non_confirmé"}
    data = body.get("data") if isinstance(body.get("data"), dict) else body
    reference = data.get("reference")
    provider_id = str(data.get("paymentIntentId") or data.get("id") or "")
    if not reference:
        raise HTTPException(422, "La notification ne contient pas la référence marchand attendue.")
    # Serialize repeated provider callbacks on PostgreSQL so only one request can
    # transition this payment from pending to verified and create its subscription.
    payment = db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == reference,
        SubscriptionPayment.payment_method == "yengapay").with_for_update())
    if payment is None or not payment.provider_payment_id or provider_id != payment.provider_payment_id:
        raise HTTPException(404, "Paiement YengaPay en attente introuvable.")
    if payment.status == PaymentStatus.verified:
        return {"received": True, "processed": True, "duplicate": True}
    # The official webhook payload distinguishes the gross customer amount
    # from the net amount after provider fees. The subscription quote is gross.
    amount = data.get("paymentGrossAmount",
        data.get("paymentAmount", data.get("amount")))
    if not amount_matches(amount, payment.amount) or data.get("currency") != "XOF":
        raise HTTPException(422, "Le montant ou la devise du paiement ne correspondent pas.")
    if not payment.plan_code:
        raise HTTPException(409, "La formule du paiement n’est pas enregistrée.")
    plan = db.get(SubscriptionPlan, payment.plan_code)
    if plan is None:
        fallback = DEFAULT_PLANS.get(payment.plan_code)
        if fallback is None:
            raise HTTPException(409, "La formule du paiement n’existe plus.")
        plan = SubscriptionPlan(code=fallback.code, label=fallback.label,
            monthly_price=fallback.monthly_price, max_products=fallback.max_products,
            max_operations_month=fallback.max_operations_month,
            max_open_credits=fallback.max_open_credits, history_days=fallback.history_days,
            voice_minutes=fallback.voice_minutes, features=fallback.features, active=True)
        db.add(plan)
        db.flush()
    now = datetime.now(timezone.utc)
    db.scalar(select(Profile.id).where(Profile.id == payment.user_id).with_for_update())
    previous = db.scalar(select(Subscription).where(Subscription.user_id == payment.user_id,
        Subscription.status == SubscriptionStatus.active,
        Subscription.started_at <= datetime.now(timezone.utc)).order_by(Subscription.expires_at.desc()).limit(1))
    start = previous.expires_at if previous and previous.expires_at > now else now
    from app.admin import add_months
    subscription = Subscription(user_id=payment.user_id, plan_code=payment.plan_code,
        status=SubscriptionStatus.active, started_at=start,
        expires_at=add_months(start, payment.months),
        grace_days=cfg.subscription_grace_days,
        plan_snapshot=payment.plan_snapshot or plan_snapshot(
            effective_plan(payment.plan_code, db)))
    db.add(subscription)
    db.flush()
    payment.subscription_id = subscription.id
    payment.status = PaymentStatus.verified
    db.add(AdminAuditLog(actor_id=None, action="payment.yengapay_verified",
        target_id=str(payment.id), justification="Webhook YengaPay signé, référence, montant et devise vérifiés."))
    db.commit()
    return {"received": True, "processed": True, "subscription_id": str(subscription.id)}
