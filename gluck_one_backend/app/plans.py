from dataclasses import dataclass, field, replace
from datetime import datetime, timedelta, timezone
from contextvars import ContextVar
from contextlib import contextmanager

from fastapi import HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import (Expense, Product, Profile, Purchase, Sale, Subscription,
                        SubscriptionPlan, SubscriptionStatus, Workspace,
                        WorkspaceDomainRecord)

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
    max_members: int | None = None
    owner_counts_toward_member_limit: bool | None = None
    description: str = ""
    billing_period: str = "monthly"
    period_months: int = 1
    sort_order: int = 100
    promo_price: int | None = None
    promo_starts_at: datetime | None = None
    promo_ends_at: datetime | None = None
    archived: bool = False
    vigie_quotas: dict[str, int] = field(default_factory=dict)


DEFAULT_PLANS = {
    "discovery": Plan("discovery", "Découverte", 0, 5, 15, 5, 3, 10,
        {"offline": False, "daily_summary": True, "weekly_chart": False, "vigie_text": True, "voice_input": False}),
    "basic": Plan("basic", "Basique", 3000, 25, 150, 15, 3650, 60,
        {"multi_workspace": True, "workspace_association": True, "workspace_delivery": True, "offline": False, "daily_summary": True, "weekly_chart": False, "vigie_text": True, "voice_input": False, "rankings": False, "basic_pdf": True, "image_export": False},
        max_members=2, owner_counts_toward_member_limit=True),
    "standard": Plan("standard", "Standard", 7500, 60, 500, 25, 3650, 160,
        {"multi_workspace": True, "workspace_association": True, "workspace_delivery": True, "workspace_restaurant": False, "workspace_hospitality": False, "workspace_import_export": False, "offline": False, "daily_summary": True, "weekly_chart": False, "vigie_text": True, "voice_input": False, "rankings": False, "basic_pdf": True, "image_export": False, "alerts": False, "full_debts": False, "detailed_pdf": True, "csv_export": False, "analytics": False},
        max_members=5, owner_counts_toward_member_limit=True),
    "complete": Plan("complete", "Complet", 15000, 150, 1500, 50, 3650, 300,
        {"multi_workspace": True, "workspace_association": True, "workspace_delivery": True, "workspace_restaurant": False, "workspace_hospitality": False, "workspace_import_export": False, "offline": False, "daily_summary": True, "weekly_chart": False, "vigie_text": True, "voice_input": False, "rankings": False, "basic_pdf": True, "image_export": False, "alerts": False, "full_debts": False, "detailed_pdf": True, "csv_export": False, "analytics": False, "assistant_advanced": False, "forecasts": False, "anomalies": False},
        max_members=10, owner_counts_toward_member_limit=True),
}

FEATURE_REGISTRY = {
    "multi_workspace": {"description": "Créer plusieurs espaces personnels, famille, commerce, association/tontine, livraison, agriculture, élevage, restauration, hôtellerie ou import-export",
        "technical_status": "available", "status_message": "Chaque espace possède son propre identifiant et ses propres données locales et serveur; l’accès supplémentaire est réservé aux forfaits qui activent ce droit."},
    "workspace_association": {"description": "Espace de groupe avec participants, cotisations, tontine et partage des bénéfices",
        "minimum_plan": "basic", "technical_status": "available",
        "status_message": "Suivi des cotisations et des répartitions calculées dans l’espace Association / tontine; les paiements et transferts restent à effectuer hors de l’application."},
    "workspace_delivery": {"description": "Espace de suivi des livraisons",
        "minimum_plan": "basic", "technical_status": "available",
        "status_message": "Enregistre les courses, clients, adresses, frais et statuts saisis manuellement; la navigation GPS, le dispatch et l’encaissement intégré ne sont pas inclus."},
    "workspace_restaurant": {"description": "Espace restauration",
        "minimum_plan": "standard",
        "technical_status": "partial", "status_message": "API backend disponible pour menus, recettes, commandes liées aux ventes et relevés d’hygiène; les écrans Flutter spécialisés et l’automatisation complète des stocks restent à livrer."},
    "workspace_hospitality": {"description": "Espace hôtellerie",
        "minimum_plan": "standard",
        "technical_status": "partial", "status_message": "API backend disponible pour chambres, réservations sans chevauchement et maintenance; les écrans Flutter, paiements et parcours complets de séjour restent à livrer."},
    "workspace_import_export": {"description": "Espace import-export",
        "minimum_plan": "standard",
        "technical_status": "partial", "status_message": "API backend disponible pour expéditions, coûts et références documentaires; les écrans Flutter et les contrôles réglementaires douaniers ne sont pas fournis."},
    "offline": {"description": "Saisie hors connexion et synchronisation des opérations locales",
        "technical_status": "partial", "status_message": "Les produits, ventes, achats, dépenses et conflits synchronisés se récupèrent sur un nouvel appareil dans la limite d’historique du forfait. Les fiches sectorielles restent en ligne et les conflits n’ont pas encore d’écran de résolution."},
    "daily_summary": {"description": "Résumé de gestion du jour",
        "technical_status": "available", "status_message": "Le résumé local du jour est disponible; il ne constitue pas une comptabilité réglementaire."},
    "weekly_chart": {"description": "Graphique hebdomadaire",
        "technical_status": "not_implemented", "status_message": "Aucun parcours graphique hebdomadaire complet n’est livré."},
    "vigie_text": {"description": "VIGIE : préparation textuelle des opérations avec validation humaine",
        "technical_status": "available", "status_message": "VIGIE prépare une proposition à partir du texte avec des règles côté serveur; chaque opération doit être vérifiée et confirmée avant son enregistrement. Aucun modèle GPT n’est appelé."},
    "voice_input": {"description": "VIGIE : dictée vocale en français",
        "technical_status": "partial", "status_message": "La dictée dépend du moteur vocal et des langues installées sur l’appareil. Android exige un service vocal disponible; la prise en charge Windows du module actuel est annoncée en bêta. Aucun essai physique micro n’a été validé sur les deux plateformes."},
    "rankings": {"description": "Classements des produits",
        "technical_status": "not_implemented", "status_message": "Aucun écran de classement n’est livré."},
    "basic_pdf": {"description": "Rapports PDF de base",
        "technical_status": "available", "status_message": "Résumé journalier exportable et partageable au format PDF dans l’application Android et Windows."},
    "image_export": {"description": "Export des rapports en image",
        "technical_status": "not_implemented", "status_message": "Aucune exportation image n’est livrée."},
    "alerts": {"description": "Alertes de stock et d’échéance",
        "technical_status": "not_implemented", "status_message": "Aucun centre d’alertes ou service de notification n’est livré."},
    "full_debts": {"description": "Suivi complet des dettes et règlements",
        "technical_status": "partial", "status_message": "Le backend et VIGIE peuvent proposer un règlement partiel, avec confirmation avant enregistrement; la validation complète des parcours Android/Windows et de leur synchronisation reste à faire."},
    "detailed_pdf": {"description": "Rapports PDF détaillés",
        "technical_status": "available", "status_message": "Rapport de période exportable en PDF avec synthèse, ventes et dépenses dans l’application Android et Windows."},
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

DEFAULTED_PLAN_FEATURES = {
    "multi_workspace", "workspace_restaurant", "workspace_hospitality", "vigie_text",
    "workspace_import_export", "workspace_association", "workspace_delivery",
}
# VIGIE text preparation is part of the base service. Paid/administrative
# limits for external AI usage are enforced separately by vigie_quota.py.
CORE_PLAN_FEATURES = {"vigie_text"}
MINIMUM_PLAN_FEATURES = {
    "workspace_association": "basic",
    "workspace_delivery": "basic",
    "workspace_restaurant": "standard",
    "workspace_hospitality": "standard",
    "workspace_import_export": "standard",
}
STANDARD_OR_HIGHER_PLAN_CODES = {"standard", "complete"}
BASIC_OR_HIGHER_PLAN_CODES = {"basic", "standard", "complete"}

QUOTA_REGISTRY = {
    "products": {"label": "Produits actifs", "limit_field": "max_products"},
    "operations_month": {"label": "Opérations du mois", "limit_field": "max_operations_month"},
    "open_credits": {"label": "Crédits clients ouverts", "limit_field": "max_open_credits"},
    "history_days": {"label": "Historique visible (jours)", "limit_field": "history_days"},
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
    # Persisted feature maps remain authoritative except for core features,
    # which are normalized below and cannot be disabled by plan configuration.
    defaults = DEFAULT_PLANS.get(row.code)
    feature_rights = (dict(row.features) if row.features is not None
        else dict(defaults.features) if defaults else {})
    # Add newly introduced entitlements to legacy plan rows only when they
    # have never been explicitly configured; explicit False remains authoritative.
    if defaults:
        for feature_id in DEFAULTED_PLAN_FEATURES:
            if feature_id not in feature_rights:
                feature_rights[feature_id] = defaults.features.get(feature_id, False)
    feature_rights = normalize_plan_features(feature_rights)
    return Plan(row.code, row.label, row.monthly_price, row.max_products,
        row.max_operations_month, row.max_open_credits, row.history_days,
        row.voice_minutes, feature_rights, row.max_members,
        row.owner_counts_toward_member_limit, row.description or "",
        row.billing_period, row.period_months, row.sort_order, row.promo_price,
        row.promo_starts_at, row.promo_ends_at, row.archived_at is not None,
        dict(row.vigie_quotas or {}))


def normalize_plan_features(features: dict | None) -> dict[str, bool]:
    """Normalize feature rights and preserve VIGIE text as a core entitlement."""
    normalized = {
        feature_id: bool(enabled) and FEATURE_REGISTRY.get(feature_id, {}).get("technical_status") == "available"
        for feature_id, enabled in (features or {}).items()
    }
    for feature_id in CORE_PLAN_FEATURES:
        if FEATURE_REGISTRY.get(feature_id, {}).get("technical_status") == "available":
            normalized[feature_id] = True
    return normalized


def plan_snapshot(plan: Plan) -> dict:
    """Persist the commercial offer and entitlements granted at purchase time."""
    result = {**plan.__dict__, "features": normalize_plan_features(plan.features)}
    for key in ("promo_starts_at", "promo_ends_at"):
        if result[key] is not None:
            result[key] = result[key].isoformat()
    return result


def plan_from_snapshot(snapshot: dict) -> Plan:
    """Restore a plan snapshot while tolerating snapshots created by older versions."""
    fields = Plan.__dataclass_fields__
    values = {key: value for key, value in snapshot.items() if key in fields}
    for key in ("promo_starts_at", "promo_ends_at"):
        if isinstance(values.get(key), str):
            values[key] = datetime.fromisoformat(values[key])
    features = dict(values.get("features") or {})
    defaults = DEFAULT_PLANS.get(values.get("code"))
    if defaults:
        for feature_id in DEFAULTED_PLAN_FEATURES:
            if feature_id not in features:
                features[feature_id] = defaults.features.get(feature_id, False)
    values["features"] = normalize_plan_features(features)
    return Plan(**values)


def effective_price(plan: Plan, now: datetime | None = None) -> int:
    now = now or datetime.now(timezone.utc)
    starts = plan.promo_starts_at
    ends = plan.promo_ends_at
    if starts and starts.tzinfo is None:
        starts = starts.replace(tzinfo=timezone.utc)
    if ends and ends.tzinfo is None:
        ends = ends.replace(tzinfo=timezone.utc)
    if plan.promo_price is not None and (starts is None or starts <= now) \
            and (ends is None or now < ends):
        return plan.promo_price
    return plan.monthly_price


def price_for_duration(plan: Plan, months: int, now: datetime | None = None) -> int:
    if months % plan.period_months:
        raise ValueError("La durée doit être un multiple de la période de facturation.")
    period_price = effective_price(plan, now)
    if plan.period_months == 1:
        annual_periods, remaining_months = divmod(months, 12)
        return period_price * (annual_periods * 10 + remaining_months)
    # Annual-only plans use the same monthly base price and two-month
    # discount as monthly plans; the billing period controls when a renewal
    # can occur, not the amount of the annual discount.
    return period_price * 10 * (months // plan.period_months)


def effective_plan(code: str, db: Session) -> Plan | None:
    row = db.get(SubscriptionPlan, code)
    if row is not None:
        return _as_plan(row)
    return DEFAULT_PLANS.get(code)


def _discovery_plan(db: Session) -> Plan:
    """Use the current server-side Discovery limits for accounts without an active plan."""
    return effective_plan("discovery", db) or DEFAULT_PLANS["discovery"]


def _available_features(plan: Plan) -> list[str]:
    return [feature_id for feature_id in plan.features
        if FEATURE_REGISTRY.get(feature_id, {}).get("technical_status") == "available"]


def _current_entitlements(plan: Plan, db: Session) -> Plan:
    """Keep the purchased price snapshot, but apply live admin-managed limits and rights."""
    configured = effective_plan(plan.code, db)
    if configured is None:
        return plan
    return replace(plan,
        max_products=configured.max_products,
        max_operations_month=configured.max_operations_month,
        max_open_credits=configured.max_open_credits,
        history_days=configured.history_days,
        voice_minutes=configured.voice_minutes,
        features=dict(configured.features),
        max_members=configured.max_members,
        owner_counts_toward_member_limit=configured.owner_counts_toward_member_limit)


def plan_is_purchasable(row: SubscriptionPlan | None) -> bool:
    """Defaults exist without rows in local unit tests; persisted archives never sell."""
    return row is None or (row.active and row.archived_at is None)


def plan_catalog(db: Session, include_archived: bool = False) -> list[dict]:
    rows = {row.code: row for row in db.scalars(select(SubscriptionPlan)).all()}
    plans = []
    codes = list(DEFAULT_PLANS)
    codes.extend(code for code in rows if code not in DEFAULT_PLANS)
    for code in codes:
        default = DEFAULT_PLANS.get(code)
        row = rows.get(code)
        plan = _as_plan(row) if row else default
        active = row.active if row else True
        if not include_archived and (not active or plan.archived):
            continue
        plans.append({**plan.__dict__, "active": active})
    return plans


def feature_catalog(db: Session) -> list[dict]:
    plans = {item["code"]: item for item in plan_catalog(db, include_archived=True)}
    return [{"id": feature_id, **definition,
        "plan_access": {code: bool(plan["features"].get(feature_id, False)
                            and definition["technical_status"] == "available")
                        for code, plan in plans.items()}}
        for feature_id, definition in FEATURE_REGISTRY.items()]


def unavailable_plan_features(features: dict[str, bool]) -> list[str]:
    """Return enabled rights whose implementation is partial or unavailable."""
    return sorted(feature_id for feature_id, enabled in features.items()
        if enabled and FEATURE_REGISTRY.get(feature_id, {}).get("technical_status")
        != "available")


def state_for_user(user_id, db: Session) -> PlanState:
    now = datetime.now(timezone.utc)
    sub = db.scalar(select(Subscription).where(Subscription.user_id == user_id)
        .where(Subscription.started_at <= now)
        .order_by(Subscription.started_at.desc(), Subscription.created_at.desc()).limit(1))
    if sub is None:
        discovery = _discovery_plan(db)
        available = _available_features(discovery)
        return PlanState(discovery, "discovery", None, None, 0, available)
    plan = (plan_from_snapshot(sub.plan_snapshot) if sub.plan_snapshot
            else effective_plan(sub.plan_code, db)) or DEFAULT_PLANS["discovery"]
    expires = sub.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    grace_ends = expires + timedelta(days=sub.grace_days)
    if sub.status == SubscriptionStatus.active and now <= grace_ends:
        current = _current_entitlements(plan, db)
        status = "active" if now <= expires else "grace_period"
    else:
        current = _discovery_plan(db)
        status = "discovery_after_expiry" if sub.status != SubscriptionStatus.suspended else "suspended"
    entitled = _available_features(current)
    return PlanState(current, status, sub.started_at, sub.expires_at,
        sub.grace_days, entitled)


def state_for_workspace(workspace_id, db: Session) -> PlanState:
    """Resolve entitlements for a workspace; preserve legacy personal subscriptions."""
    now = datetime.now(timezone.utc)
    workspace = db.get(Workspace, workspace_id)
    if workspace is None:
        raise HTTPException(404, "Espace introuvable.")
    sub = db.scalar(select(Subscription).where(Subscription.workspace_id == workspace_id,
        Subscription.started_at <= now)
        .order_by(Subscription.started_at.desc(), Subscription.created_at.desc()).limit(1))
    if sub is None and workspace.workspace_type == "personal":
        sub = db.scalar(select(Subscription).where(Subscription.workspace_id.is_(None),
            Subscription.user_id == workspace.owner_user_id, Subscription.started_at <= now)
            .order_by(Subscription.started_at.desc(), Subscription.created_at.desc()).limit(1))
    if sub is None:
        discovery = _discovery_plan(db)
        available = _available_features(discovery)
        return PlanState(discovery, "discovery", None, None, 0, available)
    plan = (plan_from_snapshot(sub.plan_snapshot) if sub.plan_snapshot
            else effective_plan(sub.plan_code, db)) or DEFAULT_PLANS["discovery"]
    expires = sub.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    grace_ends = expires + timedelta(days=sub.grace_days)
    if sub.status == SubscriptionStatus.active and now <= grace_ends:
        current = _current_entitlements(plan, db)
        status = "active" if now <= expires else "grace_period"
    else:
        current = _discovery_plan(db)
        status = "discovery_after_expiry" if sub.status != SubscriptionStatus.suspended else "suspended"
    available = _available_features(current)
    return PlanState(current, status, sub.started_at, sub.expires_at, sub.grace_days, available)


def assert_limit(profile, db: Session, resource: str, workspace_id=None) -> PlanState:
    # PostgreSQL holds this row lock until the operation commits, serializing
    # quota checks for the same user across products, credits, and operations.
    if workspace_id is None:
        locked_id = db.scalar(select(Profile.id).where(Profile.id == profile.id).with_for_update())
        if locked_id is None:
            raise HTTPException(401, "Profil utilisateur indisponible.")
        scope_column, scope_id = "user_id", profile.id
        state = state_for_user(profile.id, db)
    else:
        locked_id = db.scalar(select(Workspace.id).where(Workspace.id == workspace_id).with_for_update())
        if locked_id is None:
            raise HTTPException(404, "Espace introuvable.")
        scope_column, scope_id = "workspace_id", workspace_id
        state = state_for_workspace(workspace_id, db)
    if _quota_bypass.get():
        return state
    if resource == "products":
        actual = db.scalar(select(func.count()).select_from(Product).where(
            getattr(Product, scope_column) == scope_id, Product.archived.is_(False))) or 0
        limit = state.plan.max_products
    elif resource == "credits":
        actual = db.scalar(select(func.count()).select_from(Sale).where(
            getattr(Sale, scope_column) == scope_id, Sale.amount_paid < Sale.total_amount)) or 0
        limit = state.plan.max_open_credits
    else:
        now = datetime.now(timezone.utc)
        month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
        operation_models = [Sale, Purchase, Expense]
        if workspace_id is not None:
            operation_models.append(WorkspaceDomainRecord)
        actual = sum(db.scalar(select(func.count()).select_from(model).where(
            getattr(model, scope_column) == scope_id, model.created_at >= month_start)) or 0
            for model in operation_models)
        limit = state.plan.max_operations_month
    if limit > 0 and actual >= limit:
        noun = ("produits" if resource == "products" else
                "crédits clients ouverts" if resource == "credits" else
                "opérations ce mois-ci")
        raise HTTPException(403, {"code": "plan_limit_reached", "message": f"Limite de {limit} {noun} atteinte pour {state.plan.label}.", "plan": state.plan.code})
    return state


def quota_usage(profile, db: Session, state: PlanState, workspace_id=None) -> dict[str, dict]:
    now = datetime.now(timezone.utc)
    month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    scope = lambda model: getattr(model, "workspace_id") == workspace_id if workspace_id else getattr(model, "user_id") == profile.id
    products_used = db.scalar(select(func.count()).select_from(Product).where(
        scope(Product), Product.archived.is_(False))) or 0
    operation_models = [Sale, Purchase, Expense]
    if workspace_id is not None:
        operation_models.append(WorkspaceDomainRecord)
    operations_used = sum(db.scalar(select(func.count()).select_from(model).where(
        scope(model), model.created_at >= month_start)) or 0
        for model in operation_models)
    credits_used = db.scalar(select(func.count()).select_from(Sale).where(
        scope(Sale), Sale.amount_paid < Sale.total_amount)) or 0

    def measured(limit: int, used: int) -> dict:
        if limit == 0:
            return {"limit": 0, "used": used, "remaining": None, "status": "unlimited"}
        return {"limit": limit, "used": used, "remaining": max(0, limit - used),
                "status": "limit_reached" if used >= limit else "available"}

    return {
        "products": measured(state.plan.max_products, products_used),
        "operations_month": measured(state.plan.max_operations_month, operations_used),
        "open_credits": measured(state.plan.max_open_credits, credits_used),
        "history_days": {"limit": state.plan.history_days, "used": None,
            "remaining": None, "status": "applied_to_sync_history"},
    }


def require_feature(profile, db: Session, feature: str, workspace_id=None) -> PlanState:
    state = state_for_workspace(workspace_id, db) if workspace_id else state_for_user(profile.id, db)
    if FEATURE_REGISTRY.get(feature, {}).get("technical_status") != "available":
        raise HTTPException(403, {"code": "feature_not_available",
            "message": "Cette fonctionnalité n’est pas encore disponible dans une version complète.",
            "feature": feature})
    if not state.plan.features.get(feature, False):
        required = next((plan.label for plan in DEFAULT_PLANS.values() if plan.features.get(feature)), "formule supérieure")
        raise HTTPException(403, {"code": "plan_required", "message": f"Cette fonction nécessite la formule {required}.", "feature": feature})
    return state

