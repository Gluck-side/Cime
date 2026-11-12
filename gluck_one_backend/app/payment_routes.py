import json
import uuid
from datetime import datetime, timezone
from urllib.parse import parse_qs

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.config import settings
from app.db import get_db
from app.models import (AdminAuditLog, PaymentStatus, Profile, Subscription,
                        PaymentProviderSetting, SubscriptionPayment, SubscriptionPlan, SubscriptionStatus,
                        Workspace)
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


@router.post("/subscription/payment-intents")
async def start_subscription_payment(payload: PaymentIntentRequest,
                                     profile: CurrentProfile,
                                     workspace: ActiveWorkspace,
                                     db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "subscriptions.manage")
    provider_setting = db.get(PaymentProviderSetting, 1)
    cfg = settings()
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
                "checkout_url": existing.checkout_url, "reused": True}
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
            description=f"Abonnement GLUCK ONE {payload.plan_code}")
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
        "checkout_url": result["checkout_url"]}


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
        SubscriptionPayment.reference == reference,
        SubscriptionPayment.workspace_id == workspace.id,
        SubscriptionPayment.payment_method == "paydunya").with_for_update())
    if payment is None:
        raise HTTPException(404, "Demande de paiement introuvable dans cet espace.")
    if payment.status == PaymentStatus.verified:
        return {"processed": True, "duplicate": True, "status": "completed"}
    return await _verify_paydunya_payment(payment, db)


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
