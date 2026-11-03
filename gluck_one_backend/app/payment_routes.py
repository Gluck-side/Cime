import json
import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.config import settings
from app.db import get_db
from app.models import (AdminAuditLog, PaymentStatus, Profile, Subscription,
                        SubscriptionPayment, SubscriptionPlan, SubscriptionStatus)
from app.plans import DEFAULT_PLANS
from app.schemas import PaymentIntentRequest
from app.yengapay import (YengaPayError, YengaPayTransportError, amount_matches,
                          create_payment_intent, verify_webhook_signature)

router = APIRouter(prefix="/api/v1", tags=["paiements"])


@router.post("/subscription/payment-intents")
async def start_subscription_payment(payload: PaymentIntentRequest,
                                     profile: CurrentProfile, db: Session = Depends(get_db)):
    plan_row = db.get(SubscriptionPlan, payload.plan_code)
    plan = DEFAULT_PLANS.get(payload.plan_code)
    price = plan_row.monthly_price if plan_row else (plan.monthly_price if plan else None)
    if price is None or (plan_row is not None and not plan_row.active):
        raise HTTPException(404, "Formule indisponible.")
    amount = price * payload.months
    if amount < 100:
        raise HTTPException(422, "Le paiement automatique nécessite un montant d’au moins 100 FCFA.")
    reference = f"GLUCK-{uuid.uuid4()}"
    payment = SubscriptionPayment(user_id=profile.id, amount=amount,
        payment_method="yengapay", reference=reference, plan_code=payload.plan_code,
        months=payload.months, status=PaymentStatus.pending)
    db.add(payment)
    db.commit()
    try:
        result = await create_payment_intent(reference, amount, f"Abonnement GLUCK ONE {payload.plan_code}")
    except YengaPayTransportError as exc:
        raise HTTPException(503, {"code": "payment_status_unknown",
            "message": str(exc), "reference": reference}) from exc
    except YengaPayError as exc:
        payment.status = PaymentStatus.rejected
        db.commit()
        raise HTTPException(503, {"code": "payment_provider_unavailable", "message": str(exc)}) from exc
    payment.provider_payment_id = result["id"]
    payment.checkout_url = result["checkout_url"]
    db.commit()
    return {"reference": reference, "provider_payment_id": result["id"],
        "amount": amount, "currency": "XOF", "status": result["status"],
        "checkout_url": result["checkout_url"]}


@router.post("/webhooks/yengapay")
async def yengapay_webhook(request: Request,
        x_webhook_hash: str | None = Header(default=None, alias="x-webhook-hash"),
        db: Session = Depends(get_db)):
    cfg = settings()
    if not cfg.yengapay_webhook_secret:
        raise HTTPException(503, {"code": "webhook_unconfigured", "message": "Le secret de webhook YengaPay n’est pas configuré."})
    raw = await request.body()
    if not verify_webhook_signature(raw, x_webhook_hash,
            cfg.yengapay_webhook_secret.get_secret_value()):
        raise HTTPException(401, "Signature de notification invalide.")
    try:
        body = json.loads(raw)
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HTTPException(400, "Contenu de notification invalide.") from exc
    event_name = str(body.get("event") or body.get("type") or "").lower()
    if event_name != "payment.success":
        return {"received": True, "processed": False, "reason": "événement_non_confirmé"}
    data = body.get("data") if isinstance(body.get("data"), dict) else body
    reference = data.get("reference")
    provider_id = str(data.get("id") or "")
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
    amount = data.get("paymentAmount", data.get("amount"))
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
        grace_days=cfg.subscription_grace_days)
    db.add(subscription)
    db.flush()
    payment.subscription_id = subscription.id
    payment.status = PaymentStatus.verified
    db.add(AdminAuditLog(actor_id=None, action="payment.yengapay_verified",
        target_id=str(payment.id), justification="Webhook YengaPay signé, référence, montant et devise vérifiés."))
    db.commit()
    return {"received": True, "processed": True, "subscription_id": str(subscription.id)}
