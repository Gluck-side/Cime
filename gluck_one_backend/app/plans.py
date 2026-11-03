from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from contextvars import ContextVar
from contextlib import contextmanager

from fastapi import HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import (Expense, Product, Profile, Purchase, Sale, Subscription,
                        SubscriptionPlan, SubscriptionStatus)

_quota_bypass = ContextVar("quota_bypass", default=False)


@contextmanager
def grandfathered_sync():
    token = _quota_bypass.set(True)
    try:
        yield
    finally:
        _quota_bypass.reset(token)


@dataclass(frozen=True)
class Plan:
    code: str
    label: str
    monthly_price: int
    max_products: int
    max_operations_month: int
    max_open_credits: int
    history_days: int
    voice_minutes: int
    features: dict[str, bool]


DEFAULT_PLANS = {
    "discovery": Plan("discovery", "Découverte", 0, 5, 15, 5, 3, 10,
        {"offline": True, "daily_summary": True, "weekly_chart": True, "voice_input": True}),
    "basic": Plan("basic", "Basique", 3000, 25, 150, 15, 3650, 60,
        {"offline": True, "daily_summary": True, "weekly_chart": True, "voice_input": True, "rankings": True, "basic_pdf": True, "image_export": True}),
    "standard": Plan("standard", "Standard", 7500, 60, 500, 25, 3650, 160,
        {"offline": True, "daily_summary": True, "weekly_chart": True, "voice_input": True, "rankings": True, "basic_pdf": True, "image_export": True, "alerts": True, "full_debts": True, "detailed_pdf": True, "csv_export": True, "analytics": True}),
    "complete": Plan("complete", "Complet", 15000, 150, 1500, 50, 3650, 300,
        {"offline": True, "daily_summary": True, "weekly_chart": True, "voice_input": True, "rankings": True, "basic_pdf": True, "image_export": True, "alerts": True, "full_debts": True, "detailed_pdf": True, "csv_export": True, "analytics": True, "assistant_advanced": True, "forecasts": True, "anomalies": True}),
}

FEATURE_REGISTRY = {
    "offline": {"description": "Saisie hors connexion et synchronisation des opérations locales",
        "technical_status": "partial", "status_message": "La file d’envoi fonctionne; la récupération descendante et la résolution dans l’app restent incomplètes."},
    "daily_summary": {"description": "Résumé de gestion du jour",
        "technical_status": "available", "status_message": "Le résumé local du jour est disponible; il ne constitue pas une comptabilité réglementaire."},
    "weekly_chart": {"description": "Graphique hebdomadaire",
        "technical_status": "not_implemented", "status_message": "Aucun parcours graphique hebdomadaire complet n’est livré."},
    "voice_input": {"description": "Saisie vocale des opérations",
        "technical_status": "not_implemented", "status_message": "Le parseur backend existe, mais l’app ne propose pas de capture vocale ni de quota de minutes mesuré."},
    "rankings": {"description": "Classements des produits",
        "technical_status": "not_implemented", "status_message": "Aucun écran de classement n’est livré."},
    "basic_pdf": {"description": "Rapports PDF de base",
        "technical_status": "not_implemented", "status_message": "Aucune exportation PDF n’est livrée."},
    "image_export": {"description": "Export des rapports en image",
        "technical_status": "not_implemented", "status_message": "Aucune exportation image n’est livrée."},
    "alerts": {"description": "Alertes de stock et d’échéance",
        "technical_status": "not_implemented", "status_message": "Aucun centre d’alertes ou service de notification n’est livré."},
    "full_debts": {"description": "Suivi complet des dettes et règlements",
        "technical_status": "not_implemented", "status_message": "Le crédit initial existe; les règlements ultérieurs ne sont pas disponibles."},
    "detailed_pdf": {"description": "Rapports PDF détaillés",
        "technical_status": "not_implemented", "status_message": "Aucune exportation PDF détaillée n’est livrée."},
    "csv_export": {"description": "Export CSV",
        "technical_status": "not_implemented", "status_message": "Aucun export CSV n’est livré."},
    "analytics": {"description": "Analyses avancées",
        "technical_status": "not_implemented", "status_message": "Aucun écran d’analyses avancées n’est livré."},
    "assistant_advanced": {"description": "Assistant avancé",
        "technical_status": "not_implemented", "status_message": "Aucun assistant avancé opérationnel n’est livré."},
    "forecasts": {"description": "Prévisions commerciales",
        "technical_status": "not_implemented", "status_message": "Aucune prévision n’est calculée par l’application."},
    "anomalies": {"description": "Détection d’anomalies",
        "technical_status": "not_implemented", "status_message": "Aucune détection d’anomalies n’est livrée."},
}

QUOTA_REGISTRY = {
    "products": {"label": "Produits actifs", "limit_field": "max_products"},
    "operations_month": {"label": "Opérations du mois", "limit_field": "max_operations_month"},
    "open_credits": {"label": "Crédits clients ouverts", "limit_field": "max_open_credits"},
    "history_days": {"label": "Historique visible (jours)", "limit_field": "history_days"},
    "voice_minutes": {"label": "Saisie vocale (minutes/mois)", "limit_field": "voice_minutes"},
}


@dataclass(frozen=True)
class PlanState:
    plan: Plan
    status: str
    started_at: datetime | None
    expires_at: datetime | None
    grace_days: int
    available_features: list[str]


def _as_plan(row: SubscriptionPlan) -> Plan:
    # Once a plan row is persisted, its feature map is authoritative: an
    # administrator must be able to turn a default feature off explicitly.
    # Defaults are used only when a legacy row has a SQL NULL feature map.
    defaults = DEFAULT_PLANS.get(row.code)
    feature_rights = (dict(row.features) if row.features is not None
        else dict(defaults.features) if defaults else {})
    return Plan(row.code, row.label, row.monthly_price, row.max_products,
        row.max_operations_month, row.max_open_credits, row.history_days,
        row.voice_minutes, feature_rights)


def effective_plan(code: str, db: Session) -> Plan | None:
    row = db.get(SubscriptionPlan, code)
    if row is not None:
        return _as_plan(row)
    return DEFAULT_PLANS.get(code)


def plan_catalog(db: Session) -> list[dict]:
    rows = {row.code: row for row in db.scalars(select(SubscriptionPlan)).all()}
    plans = []
    for code, default in DEFAULT_PLANS.items():
        row = rows.get(code)
        plan = _as_plan(row) if row else default
        plans.append({**plan.__dict__, "active": row.active if row else True})
    return plans


def feature_catalog(db: Session) -> list[dict]:
    plans = {item["code"]: item for item in plan_catalog(db)}
    return [{"id": feature_id, **definition,
        "plan_access": {code: bool(plan["features"].get(feature_id, False))
                        for code, plan in plans.items()}}
        for feature_id, definition in FEATURE_REGISTRY.items()]


def state_for_user(user_id, db: Session) -> PlanState:
    now = datetime.now(timezone.utc)
    sub = db.scalar(select(Subscription).where(Subscription.user_id == user_id)
        .where(Subscription.started_at <= now)
        .order_by(Subscription.started_at.desc(), Subscription.created_at.desc()).limit(1))
    if sub is None:
        discovery = DEFAULT_PLANS["discovery"]
        available = [feature_id for feature_id in discovery.features
            if FEATURE_REGISTRY.get(feature_id, {}).get("technical_status") == "available"]
        return PlanState(discovery, "discovery", None, None, 0, available)
    plan = effective_plan(sub.plan_code, db) or DEFAULT_PLANS["discovery"]
    expires = sub.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    grace_ends = expires + timedelta(days=sub.grace_days)
    if sub.status == SubscriptionStatus.active and now <= grace_ends:
        current = plan
        status = "active" if now <= expires else "grace_period"
    else:
        current = DEFAULT_PLANS["discovery"]
        status = "discovery_after_expiry" if sub.status != SubscriptionStatus.suspended else "suspended"
    entitled = [feature_id for feature_id in current.features
        if FEATURE_REGISTRY.get(feature_id, {}).get("technical_status") == "available"]
    return PlanState(current, status, sub.started_at, sub.expires_at,
        sub.grace_days, entitled)


def assert_limit(profile, db: Session, resource: str) -> PlanState:
    # PostgreSQL holds this row lock until the operation commits, serializing
    # quota checks for the same user across products, credits, and operations.
    locked_user_id = db.scalar(select(Profile.id).where(Profile.id == profile.id).with_for_update())
    if locked_user_id is None:
        raise HTTPException(401, "Profil utilisateur indisponible.")
    state = state_for_user(profile.id, db)
    if _quota_bypass.get():
        return state
    if resource == "products":
        actual = db.scalar(select(func.count()).select_from(Product).where(
            Product.user_id == profile.id, Product.archived.is_(False))) or 0
        limit = state.plan.max_products
    elif resource == "credits":
        actual = db.scalar(select(func.count()).select_from(Sale).where(
            Sale.user_id == profile.id, Sale.amount_paid < Sale.total_amount)) or 0
        limit = state.plan.max_open_credits
    else:
        now = datetime.now(timezone.utc)
        month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
        actual = sum(db.scalar(select(func.count()).select_from(model).where(
            model.user_id == profile.id, model.occurred_at >= month_start)) or 0
            for model in (Sale, Purchase, Expense))
        limit = state.plan.max_operations_month
    if actual >= limit:
        noun = ("produits" if resource == "products" else
                "crédits clients ouverts" if resource == "credits" else
                "opérations ce mois-ci")
        raise HTTPException(403, {"code": "plan_limit_reached", "message": f"Limite de {limit} {noun} atteinte pour {state.plan.label}.", "plan": state.plan.code})
    return state


def quota_usage(profile, db: Session, state: PlanState) -> dict[str, dict]:
    now = datetime.now(timezone.utc)
    month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    products_used = db.scalar(select(func.count()).select_from(Product).where(
        Product.user_id == profile.id, Product.archived.is_(False))) or 0
    operations_used = sum(db.scalar(select(func.count()).select_from(model).where(
        model.user_id == profile.id, model.occurred_at >= month_start)) or 0
        for model in (Sale, Purchase, Expense))
    credits_used = db.scalar(select(func.count()).select_from(Sale).where(
        Sale.user_id == profile.id, Sale.amount_paid < Sale.total_amount)) or 0

    def measured(limit: int, used: int) -> dict:
        return {"limit": limit, "used": used, "remaining": max(0, limit - used),
                "status": "limit_reached" if used >= limit else "available"}

    return {
        "products": measured(state.plan.max_products, products_used),
        "operations_month": measured(state.plan.max_operations_month, operations_used),
        "open_credits": measured(state.plan.max_open_credits, credits_used),
        "history_days": {"limit": state.plan.history_days, "used": None,
            "remaining": None, "status": "applied_to_sync_history"},
        "voice_minutes": {"limit": state.plan.voice_minutes, "used": None,
            "remaining": None, "status": "not_tracked_feature_not_available"},
    }


def require_feature(profile, db: Session, feature: str) -> PlanState:
    state = state_for_user(profile.id, db)
    if not state.plan.features.get(feature, False):
        required = next((plan.label for plan in DEFAULT_PLANS.values() if plan.features.get(feature)), "formule supérieure")
        raise HTTPException(403, {"code": "plan_required", "message": f"Cette fonction nécessite la formule {required}.", "feature": feature})
    return state
