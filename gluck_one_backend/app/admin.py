import calendar
import secrets
import string
import uuid
from datetime import datetime, timezone
from typing import Annotated

import httpx
from fastapi import APIRouter, Depends, HTTPException
from pydantic import ValidationError
from sqlalchemy import func, select, text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from urllib.parse import urlparse

from app.auth import CurrentProfile
from app.config import settings
from app.db import get_db
from app.models import (AdminAuditLog, PaymentStatus, Profile, Role, Subscription,
                        SubscriptionPayment, SubscriptionPlan, SubscriptionStatus)
from app.plans import (DEFAULT_PLANS, FEATURE_REGISTRY, feature_catalog,
                       effective_plan, plan_catalog, quota_usage, state_for_user)
from app.schemas import (AdminActivation, AdminPaymentDecision, PlanRead,
                         PlanUpsert, SubscriptionMe, SubscriptionPaymentRequest)
from sqlalchemy.exc import IntegrityError

router = APIRouter(prefix="/api/v1", tags=["abonnements et administration"])


def require_admin(profile: CurrentProfile) -> Profile:
    if profile.role not in (Role.admin, Role.super_admin):
        raise HTTPException(403, {"code": "admin_required", "message": "Cette action est réservée à l’administration."})
    return profile


AdminProfile = Annotated[Profile, Depends(require_admin)]


def _secret_is_set(value) -> bool:
    return value is not None and bool(value.get_secret_value().strip())


@router.get("/admin/health")
def admin_health(admin: AdminProfile, db: Session = Depends(get_db)):
    checked_at = datetime.now(timezone.utc).isoformat()
    database = {"status": "healthy", "checked_at": checked_at}
    try:
        db.execute(text("SELECT 1"))
    except SQLAlchemyError:
        database["status"] = "unavailable"
    return {"status": "healthy" if database["status"] == "healthy" else "degraded",
        "version": "0.1.0", "checked_at": checked_at,
        "services": {"backend": {"status": "healthy", "checked_at": checked_at},
                     "database": database}}


@router.get("/admin/integrations")
def admin_integrations(admin: AdminProfile):
    cfg = settings()
    supabase_host = urlparse(cfg.supabase_url).hostname
    supabase_configured = (cfg.supabase_url.startswith("https://") and bool(supabase_host)
        and "your-project-ref" not in cfg.supabase_url
        and cfg.supabase_jwt_issuer.rstrip("/") ==
        cfg.supabase_url.rstrip("/") + "/auth/v1")
    yenga_host = urlparse(cfg.yengapay_base_url).hostname
    yenga_url = urlparse(cfg.yengapay_base_url)
    yenga_configured = all((_secret_is_set(cfg.yengapay_api_key),
                            bool(cfg.yengapay_organization_id), bool(cfg.yengapay_project_id),
                            _secret_is_set(cfg.yengapay_webhook_secret),
                            yenga_url.scheme == "https",
                            yenga_host in ("api.sandbox.yengapay.com", "api.yengapay.com"),
                            yenga_url.path.rstrip("/") == "/api/v1",
                            not yenga_url.username, not yenga_url.password,
                            not yenga_url.query, not yenga_url.fragment))
    yenga_sandbox = bool(yenga_host and yenga_host.startswith("api.sandbox."))
    return {"checked_at": datetime.now(timezone.utc).isoformat(), "services": [
        {"id": "supabase", "name": "Supabase Auth", "configured": supabase_configured,
         "status": "configured_not_checked" if supabase_configured else "missing_configuration",
         "configuration_source": "variables d’environnement du backend",
         "test_available": supabase_configured,
         "details": "Test public JWKS sans clé privée; ne vérifie pas la base ni les règles RLS."},
        {"id": "yengapay", "name": "YengaPay", "configured": bool(yenga_configured),
         "status": "configured_not_checked" if yenga_configured else "missing_configuration",
         "environment": "sandbox" if yenga_sandbox else "production_or_custom",
         "configuration_source": "variables d’environnement du backend",
         "test_available": bool(yenga_configured),
         "details": "Le test appelle uniquement l’endpoint documenté de lecture du projet; aucun paiement n’est créé."},
        {"id": "notifications", "name": "Notifications", "configured": False,
         "status": "not_implemented", "configuration_source": None,
         "test_available": False, "details": "Aucun fournisseur ni service de notification n’est intégré."},
        {"id": "backups", "name": "Sauvegardes", "configured": False,
         "status": "not_configured", "configuration_source": None,
         "test_available": False, "details": "Aucun service de sauvegarde/restauration n’est connecté à GLUCK ONE."},
    ]}


@router.post("/admin/integrations/{service}/check")
async def check_integration(service: str, admin: AdminProfile):
    try:
        cfg = settings()
    except ValidationError as exc:
        # Invalid integration settings must be reported as configuration errors,
        # before any outbound request can be made with an untrusted endpoint.
        if service == "yengapay":
            raise HTTPException(409, {"code": "integration_invalid_configuration",
                "message": "La configuration YengaPay est invalide; aucun appel externe n’a été effectué."}) from exc
        raise HTTPException(409, {"code": "integration_invalid_configuration",
            "message": "La configuration du service est invalide."}) from exc
    checked_at = datetime.now(timezone.utc).isoformat()
    if service == "supabase":
        if not (cfg.supabase_url.startswith("https://") and
                "your-project-ref" not in cfg.supabase_url):
            raise HTTPException(409, {"code": "integration_not_configured",
                "message": "Supabase n’est pas configuré avec une URL de projet valide."})
        endpoint = cfg.supabase_url.rstrip("/") + "/auth/v1/.well-known/jwks.json"
        try:
            async with httpx.AsyncClient(timeout=6, follow_redirects=False) as client:
                response = await client.get(endpoint, headers={"Accept": "application/json"})
        except httpx.HTTPError as exc:
            raise HTTPException(503, {"code": "integration_unavailable",
                "message": "Le point JWKS Supabase n’est pas joignable."}) from exc
        if response.status_code != 200:
            raise HTTPException(503, {"code": "integration_unavailable",
                "message": f"Supabase a répondu HTTP {response.status_code} au point JWKS."})
        try:
            jwks = response.json()
        except ValueError as exc:
            raise HTTPException(503, {"code": "integration_invalid_response",
                "message": "Le point JWKS Supabase n’a pas renvoyé un document JSON valide."}) from exc
        if not isinstance(jwks, dict) or not isinstance(jwks.get("keys"), list):
            raise HTTPException(503, {"code": "integration_invalid_response",
                "message": "La réponse Supabase ne correspond pas au format JWKS attendu."})
        return {"service": service, "status": "reachable", "checked_at": checked_at,
                "message": "Le point public JWKS répond. La base et les règles RLS ne sont pas testées."}
    if service == "yengapay":
        if not all((_secret_is_set(cfg.yengapay_api_key), cfg.yengapay_organization_id,
                    cfg.yengapay_project_id)):
            raise HTTPException(409, {"code": "integration_not_configured",
                "message": "Les identifiants YengaPay requis ne sont pas configurés côté serveur."})
        yenga_url = urlparse(cfg.yengapay_base_url)
        yenga_host = yenga_url.hostname
        if (yenga_url.scheme != "https" or
                yenga_host not in ("api.sandbox.yengapay.com", "api.yengapay.com") or
                yenga_url.path.rstrip("/") != "/api/v1" or yenga_url.username or
                yenga_url.password or yenga_url.query or yenga_url.fragment):
            raise HTTPException(409, {"code": "integration_host_not_allowed",
                "message": "L’hôte YengaPay doit être le domaine sandbox ou production officiel."})
        endpoint = (f"{cfg.yengapay_base_url.rstrip('/')}/groups/"
            f"{cfg.yengapay_organization_id}/project/current/{cfg.yengapay_project_id}")
        headers = {"x-api-key": cfg.yengapay_api_key.get_secret_value(),
                   "Accept": "application/json"}
        try:
            async with httpx.AsyncClient(timeout=8, follow_redirects=False) as client:
                response = await client.get(endpoint, headers=headers)
        except httpx.HTTPError as exc:
            raise HTTPException(503, {"code": "integration_unavailable",
                "message": "YengaPay n’a pas pu être joint; aucun paiement n’a été créé."}) from exc
        if response.status_code != 200:
            raise HTTPException(503, {"code": "integration_check_failed",
                "message": f"YengaPay a répondu HTTP {response.status_code}; vérifiez le projet et les identifiants côté serveur."})
        return {"service": service, "status": "reachable", "checked_at": checked_at,
                "message": "L’API YengaPay a confirmé l’accès au projet. Aucun paiement n’a été créé."}
    raise HTTPException(404, {"code": "integration_check_unsupported",
        "message": "Aucun test de connexion n’est implémenté pour ce service."})


@router.get("/admin/subscriptions")
def list_subscriptions(admin: AdminProfile, db: Session = Depends(get_db), limit: int = 100):
    limit = max(1, min(limit, 500))
    rows = db.execute(select(Subscription, Profile).join(Profile, Profile.id == Subscription.user_id)
        .order_by(Subscription.created_at.desc()).limit(limit)).all()
    return [{"id": str(sub.id), "user_id": str(user.id), "full_name": user.full_name,
        "phone_number": user.phone_number, "plan_code": sub.plan_code,
        "status": sub.status.value, "started_at": sub.started_at,
        "expires_at": sub.expires_at, "grace_days": sub.grace_days,
        "created_at": sub.created_at} for sub, user in rows]


@router.get("/admin/audit-log")
def list_admin_audit_log(admin: AdminProfile, db: Session = Depends(get_db), limit: int = 100):
    limit = max(1, min(limit, 500))
    rows = db.execute(select(AdminAuditLog, Profile.full_name).outerjoin(
        Profile, Profile.id == AdminAuditLog.actor_id)
        .order_by(AdminAuditLog.created_at.desc()).limit(limit)).all()
    return [{"id": str(log.id), "actor_id": str(log.actor_id) if log.actor_id else None,
        "actor_name": actor_name, "action": log.action, "target_id": log.target_id,
        "justification": log.justification, "created_at": log.created_at}
        for log, actor_name in rows]


@router.get("/subscription/plans")
def subscription_plans(db: Session = Depends(get_db)):
    return {"plans": plan_catalog(db), "features": feature_catalog(db)}


@router.get("/subscription/me", response_model=SubscriptionMe)
def subscription_me(profile: CurrentProfile, db: Session = Depends(get_db)):
    state = state_for_user(profile.id, db)
    feature_access = [{"id": feature_id, **details,
        "plan_entitled": bool(state.plan.features.get(feature_id, False))}
        for feature_id, details in FEATURE_REGISTRY.items()]
    return {"plan": {**state.plan.__dict__, "active": True}, "status": state.status,
            "started_at": state.started_at, "expires_at": state.expires_at,
            "grace_days": state.grace_days,
            "available_features": state.available_features,
            "feature_access": feature_access,
            "quota_usage": quota_usage(profile, db, state)}


@router.post("/subscription/payment-requests", status_code=201)
def create_subscription_payment_request(payload: SubscriptionPaymentRequest,
        profile: CurrentProfile, db: Session = Depends(get_db)):
    locked_id = db.scalar(select(Profile.id).where(Profile.id == profile.id).with_for_update())
    if locked_id is None:
        raise HTTPException(404, "Compte introuvable.")
    plan = effective_plan(payload.plan_code, db)
    row = db.get(SubscriptionPlan, payload.plan_code)
    if plan is None or (row is not None and not row.active):
        raise HTTPException(404, "Formule indisponible.")
    state = state_for_user(profile.id, db)
    if state.status in ("active", "grace_period") and state.plan.code != payload.plan_code:
        raise HTTPException(409, {"code": "plan_change_policy_unconfigured",
            "message": "Les règles de changement de formule en cours d’abonnement ne sont pas encore définies."})
    expected = plan.monthly_price * payload.months
    if payload.amount != expected:
        raise HTTPException(422, {"code": "payment_amount_mismatch",
            "message": f"Le montant attendu pour cette formule et cette durée est {expected} FCFA."})
    if db.scalar(select(SubscriptionPayment.id).where(
            SubscriptionPayment.reference == payload.reference)):
        raise HTTPException(409, {"code": "payment_reference_exists",
            "message": "Cette référence de paiement a déjà été déclarée."})
    payment = SubscriptionPayment(user_id=profile.id, amount=payload.amount,
        payment_method=payload.payment_method, reference=payload.reference,
        plan_code=payload.plan_code, months=payload.months, status=PaymentStatus.pending)
    db.add(payment)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(409, {"code": "payment_reference_exists",
            "message": "Cette référence de paiement a déjà été déclarée."}) from exc
    return {"id": str(payment.id), "reference": payment.reference,
        "plan_code": payment.plan_code, "months": payment.months,
        "amount": payment.amount, "currency": "XOF", "status": payment.status.value,
        "message": "La demande reste en attente jusqu’à la vérification manuelle."}


@router.get("/subscription/payments/me")
def my_subscription_payments(profile: CurrentProfile, db: Session = Depends(get_db), limit: int = 50):
    limit = max(1, min(limit, 100))
    rows = db.scalars(select(SubscriptionPayment).where(
        SubscriptionPayment.user_id == profile.id)
        .order_by(SubscriptionPayment.created_at.desc()).limit(limit)).all()
    return [{"id": str(row.id), "reference": row.reference, "amount": row.amount,
        "payment_method": row.payment_method, "plan_code": row.plan_code,
        "months": row.months, "status": row.status.value, "created_at": row.created_at}
        for row in rows]


@router.get("/admin/overview")
def admin_overview(admin: AdminProfile, db: Session = Depends(get_db)):
    users = db.scalar(select(func.count()).select_from(Profile)) or 0
    active_subs = db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.status == SubscriptionStatus.active)) or 0
    paid = db.scalar(select(func.coalesce(func.sum(SubscriptionPayment.amount), 0)).where(
        SubscriptionPayment.status == PaymentStatus.verified)) or 0
    return {"users_total": users, "subscriptions_active": active_subs,
            "verified_payments_fcfa": int(paid)}


@router.get("/admin/users")
def list_users(admin: AdminProfile, db: Session = Depends(get_db), limit: int = 100):
    limit = max(1, min(limit, 500))
    rows = db.scalars(select(Profile).order_by(Profile.created_at.desc()).limit(limit)).all()
    return [{"id": str(row.id), "phone_number": row.phone_number,
             "full_name": row.full_name, "role": row.role.value,
             "created_at": row.created_at} for row in rows]


@router.get("/admin/payments")
def list_subscription_payments(admin: AdminProfile, db: Session = Depends(get_db), limit: int = 100):
    limit = max(1, min(limit, 500))
    rows = db.execute(select(SubscriptionPayment, Profile)
        .join(Profile, Profile.id == SubscriptionPayment.user_id)
        .order_by(SubscriptionPayment.created_at.desc())
        .limit(limit)).all()
    return [{"id": str(payment.id), "user_id": str(user.id),
        "full_name": user.full_name, "phone_number": user.phone_number,
        "amount": payment.amount, "payment_method": payment.payment_method,
        "reference": payment.reference, "plan_code": payment.plan_code,
        "months": payment.months, "status": payment.status.value,
        "created_at": payment.created_at} for payment, user in rows]


@router.get("/admin/plans", response_model=list[PlanRead])
def list_plans(admin: AdminProfile, db: Session = Depends(get_db)):
    return sorted(plan_catalog(db), key=lambda plan: plan["monthly_price"])


@router.get("/admin/feature-registry")
def admin_feature_registry(admin: AdminProfile, db: Session = Depends(get_db)):
    return feature_catalog(db)


@router.get("/admin/subscription-settings")
def admin_subscription_settings(admin: AdminProfile):
    return {"grace_days": settings().subscription_grace_days,
        "source": "SUBSCRIPTION_GRACE_DAYS (configuration serveur)",
        "default_days": 7}


@router.put("/admin/plans/{code}", response_model=PlanRead)
def update_plan(code: str, payload: PlanUpsert, admin: AdminProfile, db: Session = Depends(get_db)):
    if code not in DEFAULT_PLANS:
        raise HTTPException(404, "Formule inconnue.")
    unknown_features = set(payload.features) - set(FEATURE_REGISTRY)
    if unknown_features:
        raise HTTPException(422, {"code": "unknown_feature",
            "message": "La formule contient un identifiant de fonctionnalité inconnu."})
    normalized_payload = payload.model_dump()
    normalized_payload["features"] = {**DEFAULT_PLANS[code].features, **payload.features}
    row = db.get(SubscriptionPlan, code)
    if row is None:
        row = SubscriptionPlan(code=code, **normalized_payload)
        db.add(row)
    else:
        for key, value in normalized_payload.items():
            setattr(row, key, value)
    db.add(AdminAuditLog(actor_id=admin.id, action="plan.updated", target_id=code,
        justification="Mise à jour de formule via GLUCK ONE ADMIN"))
    db.commit()
    db.refresh(row)
    return row


def add_months(value: datetime, months: int) -> datetime:
    month_index = value.month - 1 + months
    year = value.year + month_index // 12
    month = month_index % 12 + 1
    day = min(value.day, calendar.monthrange(year, month)[1])
    return value.replace(year=year, month=month, day=day)


def _subscription_start(user_id: uuid.UUID, db: Session, now: datetime) -> datetime:
    locked_id = db.scalar(select(Profile.id).where(Profile.id == user_id).with_for_update())
    if locked_id is None:
        raise HTTPException(404, "Compte introuvable.")
    previous = db.scalar(select(Subscription).where(Subscription.user_id == user_id,
        Subscription.status == SubscriptionStatus.active,
        Subscription.started_at <= now).order_by(Subscription.expires_at.desc()).limit(1))
    return previous.expires_at if previous and previous.expires_at > now else now


@router.post("/admin/payments/{payment_id}/approve")
def approve_subscription_payment(payment_id: uuid.UUID, payload: AdminPaymentDecision,
        admin: AdminProfile, db: Session = Depends(get_db)):
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.id == payment_id).with_for_update())
    if payment is None:
        raise HTTPException(404, "Demande de paiement introuvable.")
    if payment.status != PaymentStatus.pending:
        raise HTTPException(409, {"code": "payment_not_pending",
            "message": f"La demande est déjà au statut {payment.status.value}."})
    if payment.payment_method not in {"orange_money", "moov_money", "telecel_money", "wave"}:
        raise HTTPException(409, {"code": "manual_payment_required",
            "message": "Cette demande doit être confirmée par son fournisseur de paiement, pas manuellement."})
    if not payment.plan_code:
        raise HTTPException(409, "La demande ne contient pas de formule.")
    plan = effective_plan(payment.plan_code, db)
    plan_row = db.get(SubscriptionPlan, payment.plan_code)
    if plan is None or (plan_row is not None and not plan_row.active):
        raise HTTPException(409, "La formule de la demande n’existe plus.")
    if payment.amount != plan.monthly_price * payment.months:
        raise HTTPException(409, {"code": "payment_amount_mismatch",
            "message": "Le montant enregistré ne correspond plus au tarif actuel de la formule."})
    now = datetime.now(timezone.utc)
    start = _subscription_start(payment.user_id, db, now)
    state = state_for_user(payment.user_id, db)
    if state.status in ("active", "grace_period") and state.plan.code != payment.plan_code:
        raise HTTPException(409, {"code": "plan_change_policy_unconfigured",
            "message": "Les règles de changement de formule doivent être approuvées avant cette validation."})
    expires = add_months(start, payment.months)
    subscription = Subscription(user_id=payment.user_id, plan_code=payment.plan_code,
        status=SubscriptionStatus.active, started_at=start, expires_at=expires,
        grace_days=settings().subscription_grace_days)
    db.add(subscription)
    db.flush()
    payment.subscription_id = subscription.id
    payment.status = PaymentStatus.verified
    payment.verified_by = admin.id
    db.add(AdminAuditLog(actor_id=admin.id, action="subscription.payment_approved",
        target_id=str(payment.id), justification=payload.justification.strip()))
    db.commit()
    return {"payment_id": str(payment.id), "subscription_id": str(subscription.id),
        "status": payment.status.value, "started_at": start, "expires_at": expires}


@router.post("/admin/payments/{payment_id}/reject")
def reject_subscription_payment(payment_id: uuid.UUID, payload: AdminPaymentDecision,
        admin: AdminProfile, db: Session = Depends(get_db)):
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.id == payment_id).with_for_update())
    if payment is None:
        raise HTTPException(404, "Demande de paiement introuvable.")
    if payment.status != PaymentStatus.pending:
        raise HTTPException(409, {"code": "payment_not_pending",
            "message": f"La demande est déjà au statut {payment.status.value}."})
    payment.status = PaymentStatus.rejected
    payment.verified_by = admin.id
    db.add(AdminAuditLog(actor_id=admin.id, action="subscription.payment_rejected",
        target_id=str(payment.id), justification=payload.justification.strip()))
    db.commit()
    return {"payment_id": str(payment.id), "status": payment.status.value}


@router.post("/admin/subscriptions/activate")
def activate_subscription(payload: AdminActivation, admin: AdminProfile,
                          db: Session = Depends(get_db)):
    user = db.get(Profile, payload.user_id)
    plan = db.get(SubscriptionPlan, payload.plan_code)
    if plan is None and payload.plan_code in DEFAULT_PLANS:
        from app.plans import DEFAULT_PLANS
        source = DEFAULT_PLANS[payload.plan_code]
        plan = SubscriptionPlan(code=source.code, label=source.label,
            monthly_price=source.monthly_price, max_products=source.max_products,
            max_operations_month=source.max_operations_month,
            max_open_credits=source.max_open_credits, history_days=source.history_days,
            voice_minutes=source.voice_minutes, features=source.features, active=True)
        db.add(plan)
        db.flush()
    if user is None or plan is None or not plan.active:
        raise HTTPException(404, "Compte ou formule active introuvable.")
    if payload.payment_amount < plan.monthly_price * payload.months:
        raise HTTPException(422, "Le paiement enregistré est inférieur au tarif de la formule.")
    if db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == payload.reference)):
        raise HTTPException(409, "Cette référence de paiement existe déjà.")
    now = datetime.now(timezone.utc)
    db.scalar(select(Profile.id).where(Profile.id == user.id).with_for_update())
    previous = db.scalar(select(Subscription).where(Subscription.user_id == user.id,
        Subscription.status == SubscriptionStatus.active,
        Subscription.started_at <= now).order_by(Subscription.expires_at.desc()).limit(1))
    start = previous.expires_at if previous and previous.expires_at > now else now
    expiry = add_months(start, payload.months)
    subscription = Subscription(user_id=user.id, plan_code=plan.code,
        status=SubscriptionStatus.active, started_at=start, expires_at=expiry,
        grace_days=settings().subscription_grace_days)
    db.add(subscription)
    db.flush()
    payment = SubscriptionPayment(user_id=user.id, subscription_id=subscription.id,
        amount=payload.payment_amount, payment_method=payload.payment_method,
        reference=payload.reference, plan_code=plan.code, months=payload.months,
        status=PaymentStatus.verified, verified_by=admin.id)
    db.add(payment)
    db.add(AdminAuditLog(actor_id=admin.id, action="subscription.activated",
        target_id=str(user.id), justification=payload.justification.strip()))
    db.commit()
    return {"subscription_id": str(subscription.id), "plan": plan.code,
            "status": subscription.status.value, "expires_at": expiry}


@router.post("/admin/users/{user_id}/reset-pin")
def reset_pin(user_id: uuid.UUID, admin: AdminProfile, db: Session = Depends(get_db)):
    cfg = settings()
    user = db.get(Profile, user_id)
    if user is None:
        raise HTTPException(404, "Compte introuvable.")
    if not cfg.supabase_service_role_key:
        raise HTTPException(503, {"code": "admin_auth_unconfigured", "message": "La clé d’administration Supabase n’est pas configurée."})
    pin = "".join(secrets.choice(string.digits) for _ in range(6))
    base = cfg.supabase_url.rstrip("/")
    key = cfg.supabase_service_role_key.get_secret_value()
    try:
        response = httpx.put(f"{base}/auth/v1/admin/users/{user.id}",
            headers={"apikey": key, "Authorization": f"Bearer {key}"},
            json={"password": pin}, timeout=10)
        response.raise_for_status()
    except httpx.HTTPError as exc:
        raise HTTPException(502, {"code": "auth_admin_failed", "message": "La réinitialisation Supabase a échoué."}) from exc
    user.must_change_pin = True
    db.add(AdminAuditLog(actor_id=admin.id, action="auth.pin_reset",
        target_id=str(user.id), justification="Réinitialisation du PIN déclenchée par un administrateur"))
    db.commit()
    # The temporary PIN is returned once; never persist or log it.
    return {"user_id": str(user.id), "temporary_pin": pin, "must_change_pin": True}
