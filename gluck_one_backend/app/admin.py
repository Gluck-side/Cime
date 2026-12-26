import calendar
import json
import os
import secrets
import uuid
from datetime import datetime, timedelta, timezone
from typing import Annotated

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field, ValidationError
from sqlalchemy import delete, func, select, text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from urllib.parse import urlparse

from app.auth import CurrentProfile
from app.config import settings
from app.db import get_db
from app.legal_defaults import DEFAULT_LEGAL_DOCUMENTS
from app.models import (AdminAuditLog, AdminPermissionGrant, PaymentStatus, Profile, Role, Subscription,
                        PaymentProviderSetting, PlatformSetting, SubscriptionPayment, SubscriptionPlan, SubscriptionStatus,
                        VigieRuntimeConfig, VigieUsageEvent,
                        ProspectingActivity, Workspace, WorkspaceInvitation, WorkspaceMember,
                        WorkspaceSettings, WorkspaceType)
from app.plans import (DEFAULT_PLANS, FEATURE_REGISTRY, effective_plan,
                       effective_price, feature_catalog, plan_catalog,
                       plan_is_purchasable,
                       plan_snapshot, price_for_duration, quota_usage,
                       state_for_user, state_for_workspace,
                       unavailable_plan_features)
from app.schemas import (AdminAccessUpdate, AdminActionJustification, AdminActivation, AdminPaymentDecision,
                         CancellationWindowUpdate, PlanRead,
                         PlanCreate, PlanUpsert, PaymentProviderSettingUpdate,
                         ManualPaymentMethodsUpdate,
                         LegalDocumentUpdate, SupportContactUpdate, SubscriptionMe,
                         VigieRuntimeConfigUpdate,
                         SubscriptionPaymentRequest)
from app.workspace_routes import (ActiveWorkspace, ensure_personal_workspace,
                                  require_workspace_permission)
from app.workspace_routes import _seed_workspace_catalog
from app.prospecting_routes import (ACTIVITY_PERMISSIONS, ROLE_LABELS_DEFAULT,
                                    ROLE_PERMISSIONS_DEFAULT)
from app.twilio_whatsapp import configured as twilio_whatsapp_configured
from app.vigie_models import DEFAULT_VIGIE_MODEL, effective_vigie_model
from sqlalchemy.exc import IntegrityError

router = APIRouter(prefix="/api/v1", tags=["abonnements et administration"])


ADMIN_PERMISSION_REGISTRY = {
    "dashboard.read": ("Tableau de bord", "Voir les indicateurs et la santé des services."),
    "integrations.read": ("Intégrations", "Consulter et tester les intégrations configurées."),
    "payment_provider.read": ("État du prestataire", "Consulter l’état et la configuration publique PayDunya."),
    "users.read": ("Comptes utilisateurs", "Consulter les comptes clients."),
    "users.auth_support": ("Assistance aux comptes", "Déclencher un accès provisoire à usage unique pour aider un client."),
    "workspaces.read": ("Entreprises et équipes", "Consulter les espaces et les équipes."),
    "subscriptions.read": ("Abonnements", "Consulter les formules souscrites."),
    "subscriptions.manage": ("Gestion des abonnements", "Enregistrer une activation manuelle avec justification."),
    "plans.read": ("Formules", "Consulter les formules, limites et fonctionnalités."),
    "plans.manage": ("Gestion des formules", "Modifier les prix, limites et droits des formules."),
    "payments.read": ("Paiements", "Consulter les demandes et leur historique."),
    "payments.review": ("Validation des paiements", "Examiner une demande manuelle et consigner la décision."),
    "audit.read": ("Journal d’administration", "Consulter les actions administratives."),
    "platform.read": ("Paramètres de plateforme", "Consulter les coordonnées et documents publiés."),
    "legal_documents.manage": ("Documents juridiques", "Modifier les textes visibles par les utilisateurs."),
    "support_contact.manage": ("Contact d’assistance", "Modifier le contact public d’assistance."),
    "activity_settings.manage": ("Règles d’annulation", "Régler le délai d’annulation des ventes et achats."),
}


def _enforce_super_admin_owner(profile: Profile) -> None:
    """Bind the sole Super Admin role to the configured Supabase Auth user id."""
    owner_id = settings().super_admin_owner_user_id
    if owner_id is not None and profile.id != owner_id:
        raise HTTPException(403, {"code": "super_admin_owner_only",
            "message": "Cette autorité est réservée au compte propriétaire CIME."})


def require_admin(profile: CurrentProfile) -> Profile:
    if profile.role not in (Role.admin, Role.super_admin):
        raise HTTPException(403, {"code": "admin_required", "message": "Cette action est réservée à l’administration."})
    if profile.role is Role.super_admin:
        _enforce_super_admin_owner(profile)
    return profile


AdminProfile = Annotated[Profile, Depends(require_admin)]


def require_admin_permission(permission_key: str):
    if permission_key not in ADMIN_PERMISSION_REGISTRY:
        raise ValueError(f"Unknown CIME admin permission: {permission_key}")

    def check_permission(profile: CurrentProfile,
                         db: Session = Depends(get_db)) -> Profile:
        if profile.role is Role.super_admin:
            _enforce_super_admin_owner(profile)
            return profile
        if profile.role is not Role.admin:
            raise HTTPException(403, {"code": "admin_required",
                "message": "Cette action est réservée à l’administration."})
        if db.get(AdminPermissionGrant, (profile.id, permission_key)) is None:
            raise HTTPException(403, {"code": "admin_permission_required",
                "permission": permission_key,
                "message": "Cette action ne fait pas partie des droits accordés à votre compte."})
        return profile

    return check_permission


AdminDashboard = Annotated[Profile, Depends(require_admin_permission("dashboard.read"))]
AdminIntegrationsRead = Annotated[Profile, Depends(require_admin_permission("integrations.read"))]
AdminPaymentProviderRead = Annotated[Profile, Depends(require_admin_permission("payment_provider.read"))]
AdminUsersRead = Annotated[Profile, Depends(require_admin_permission("users.read"))]
AdminAccountSupport = Annotated[Profile, Depends(require_admin_permission("users.auth_support"))]
AdminWorkspacesRead = Annotated[Profile, Depends(require_admin_permission("workspaces.read"))]
AdminSubscriptionsRead = Annotated[Profile, Depends(require_admin_permission("subscriptions.read"))]
AdminSubscriptionsManage = Annotated[Profile, Depends(require_admin_permission("subscriptions.manage"))]
AdminPlansRead = Annotated[Profile, Depends(require_admin_permission("plans.read"))]
AdminPlansManage = Annotated[Profile, Depends(require_admin_permission("plans.manage"))]
AdminPaymentsRead = Annotated[Profile, Depends(require_admin_permission("payments.read"))]
AdminPaymentsReview = Annotated[Profile, Depends(require_admin_permission("payments.review"))]
AdminAuditRead = Annotated[Profile, Depends(require_admin_permission("audit.read"))]
AdminPlatformRead = Annotated[Profile, Depends(require_admin_permission("platform.read"))]
AdminLegalManage = Annotated[Profile, Depends(require_admin_permission("legal_documents.manage"))]
AdminSupportContactManage = Annotated[Profile, Depends(require_admin_permission("support_contact.manage"))]
AdminActivitySettingsManage = Annotated[Profile, Depends(require_admin_permission("activity_settings.manage"))]


def require_super_admin(profile: CurrentProfile) -> Profile:
    if profile.role is not Role.super_admin:
        raise HTTPException(403, {"code": "super_admin_required",
            "message": "Cette modification est réservée au Super Administrateur."})
    _enforce_super_admin_owner(profile)
    return profile


SuperAdminProfile = Annotated[Profile, Depends(require_super_admin)]


MANUAL_PAYMENT_METHODS_KEY = "manual_payment_methods"
MANUAL_PAYMENT_CHECKOUT_KEY = "manual_payment_checkout_enabled"
MANUAL_PAYMENT_METHOD_NAMES = {
    "orange_money": "Orange Money",
    "moov_money": "Moov Money",
    "telecel_money": "Telecel Money",
    "wave": "Wave",
}


def _manual_payment_methods(db: Session) -> dict:
    methods = {key: {"enabled": False, "number": "", "holder_name": "",
        "instructions": "", "account_reference": None}
        for key in MANUAL_PAYMENT_METHOD_NAMES}
    setting = db.get(PlatformSetting, MANUAL_PAYMENT_METHODS_KEY)
    if setting is None:
        return methods
    try:
        saved = json.loads(setting.value)
    except (TypeError, ValueError):
        return methods
    if not isinstance(saved, dict):
        return methods
    for key, value in saved.items():
        if key in methods and isinstance(value, dict):
            methods[key] = {**methods[key], **value}
    return methods


def _manual_payment_methods_read(methods: dict) -> dict:
    return {"methods": [{"code": key, "name": MANUAL_PAYMENT_METHOD_NAMES[key],
        **methods[key]} for key in MANUAL_PAYMENT_METHOD_NAMES]}


def manual_payment_checkout_enabled(db: Session) -> bool:
    setting = db.get(PlatformSetting, MANUAL_PAYMENT_CHECKOUT_KEY)
    return bool(setting and setting.value.strip().lower() == "true")


@router.get("/subscription/payment-methods")
def subscription_payment_methods(profile: CurrentProfile, db: Session = Depends(get_db)):
    methods = _manual_payment_methods(db)
    return {"methods": [{"code": key, "name": MANUAL_PAYMENT_METHOD_NAMES[key],
        **value} for key, value in methods.items() if value.get("enabled") is True]}


@router.get("/admin/manual-payment-methods")
def admin_manual_payment_methods(admin: SuperAdminProfile, db: Session = Depends(get_db)):
    setting = db.get(PlatformSetting, MANUAL_PAYMENT_METHODS_KEY)
    return {**_manual_payment_methods_read(_manual_payment_methods(db)),
        "checkout_enabled": manual_payment_checkout_enabled(db),
        "updated_at": setting.updated_at if setting else None,
        "updated_by": str(setting.updated_by) if setting and setting.updated_by else None}


@router.put("/admin/manual-payment-methods")
def update_admin_manual_payment_methods(payload: ManualPaymentMethodsUpdate,
        admin: SuperAdminProfile, db: Session = Depends(get_db)):
    setting = db.scalar(select(PlatformSetting).where(
        PlatformSetting.key == MANUAL_PAYMENT_METHODS_KEY).with_for_update())
    checkout_setting = db.scalar(select(PlatformSetting).where(
        PlatformSetting.key == MANUAL_PAYMENT_CHECKOUT_KEY).with_for_update())
    old_methods = _manual_payment_methods(db)
    old_checkout_enabled = manual_payment_checkout_enabled(db)
    new_methods = {key: value.model_dump() for key, value in payload.methods.items()}
    now = datetime.now(timezone.utc)
    encoded = json.dumps(new_methods, ensure_ascii=False, sort_keys=True)
    if setting is None:
        setting = PlatformSetting(key=MANUAL_PAYMENT_METHODS_KEY, value=encoded,
            updated_by=admin.id, updated_at=now)
        db.add(setting)
    else:
        setting.value = encoded
        setting.updated_by = admin.id
        setting.updated_at = now
    if checkout_setting is None:
        checkout_setting = PlatformSetting(key=MANUAL_PAYMENT_CHECKOUT_KEY,
            value=str(payload.checkout_enabled).lower(), updated_by=admin.id,
            updated_at=now)
        db.add(checkout_setting)
    else:
        checkout_setting.value = str(payload.checkout_enabled).lower()
        checkout_setting.updated_by = admin.id
        checkout_setting.updated_at = now
    if old_methods != new_methods or old_checkout_enabled != payload.checkout_enabled:
        db.add(AdminAuditLog(actor_id=admin.id,
            action="payment.manual_methods.updated",
            target_id=MANUAL_PAYMENT_METHODS_KEY,
            justification=payload.justification.strip(),
            old_value={"methods": old_methods, "checkout_enabled": old_checkout_enabled},
            new_value={"methods": new_methods, "checkout_enabled": payload.checkout_enabled}))
    db.commit()
    return {**_manual_payment_methods_read(new_methods),
        "checkout_enabled": payload.checkout_enabled,
        "updated_at": setting.updated_at, "updated_by": str(admin.id)}


def _secret_is_set(value) -> bool:
    return value is not None and bool(value.get_secret_value().strip())


def _https_url_is_configured(value: str | None) -> bool:
    """Check URL shape only; this does not establish public reachability."""
    if not value:
        return False
    parsed = urlparse(value)
    return (parsed.scheme == "https" and bool(parsed.hostname)
            and parsed.username is None and parsed.password is None)


def _admin_permissions(user_id: uuid.UUID, db: Session) -> list[str]:
    return sorted(db.scalars(select(AdminPermissionGrant.permission_key).where(
        AdminPermissionGrant.user_id == user_id)).all())


@router.get("/admin/access/me")
def current_admin_access(admin: AdminProfile, db: Session = Depends(get_db)):
    permissions = (sorted(ADMIN_PERMISSION_REGISTRY) if admin.role is Role.super_admin
        else _admin_permissions(admin.id, db))
    return {"id": str(admin.id), "full_name": admin.full_name, "role": admin.role.value,
        "must_change_pin": admin.must_change_pin, "permissions": permissions}


@router.get("/admin/permissions")
def list_admin_permissions(admin: SuperAdminProfile):
    return [{"key": key, "label": label, "description": description}
        for key, (label, description) in ADMIN_PERMISSION_REGISTRY.items()]


@router.get("/admin/administrators")
def list_delegated_administrators(admin: SuperAdminProfile,
                                  db: Session = Depends(get_db)):
    rows = db.scalars(select(Profile).where(Profile.role == Role.admin)
        .order_by(Profile.created_at.desc())).all()
    return [{"id": str(row.id), "full_name": row.full_name,
        "phone_number": row.phone_number, "created_at": row.created_at,
        "permissions": _admin_permissions(row.id, db)} for row in rows]


@router.put("/admin/users/{user_id}/admin-access")
def update_delegated_admin_access(user_id: uuid.UUID, payload: AdminAccessUpdate,
        admin: SuperAdminProfile, db: Session = Depends(get_db)):
    if user_id == admin.id:
        raise HTTPException(409, {"code": "cannot_change_own_admin_access",
            "message": "Le Super Administrateur ne peut pas modifier ses propres droits."})
    target = db.scalar(select(Profile).where(Profile.id == user_id).with_for_update())
    if target is None:
        raise HTTPException(404, "Compte utilisateur introuvable.")
    if target.role is Role.super_admin:
        raise HTTPException(409, {"code": "super_admin_access_is_owner_only",
            "message": "Les droits du Super Administrateur ne peuvent pas être délégués ni modifiés ici."})
    if target.role not in (Role.merchant, Role.admin):
        raise HTTPException(409, {"code": "account_role_not_delegable",
            "message": "Seul un compte commerçant peut rejoindre le cercle des administrateurs."})
    requested = set(payload.permissions)
    unknown = requested - set(ADMIN_PERMISSION_REGISTRY)
    if unknown:
        raise HTTPException(422, {"code": "unknown_admin_permission",
            "message": "Un ou plusieurs droits demandés ne sont pas reconnus."})
    if payload.role == "merchant" and requested:
        raise HTTPException(422, {"code": "merchant_cannot_keep_admin_permissions",
            "message": "Retirez les droits administrateur avant de repasser ce compte en compte commerçant."})

    old_role = target.role.value
    old_permissions = _admin_permissions(target.id, db)
    target.role = Role(payload.role)
    db.execute(delete(AdminPermissionGrant).where(
        AdminPermissionGrant.user_id == target.id))
    if payload.role == "admin":
        db.add_all(AdminPermissionGrant(user_id=target.id,
            permission_key=key, granted_by=admin.id) for key in sorted(requested))
    db.add(AdminAuditLog(actor_id=admin.id, action="admin.access.updated",
        target_id=str(target.id), justification=payload.justification.strip(),
        old_value={"role": old_role, "permissions": old_permissions},
        new_value={"role": payload.role, "permissions": sorted(requested)}))
    db.commit()
    return {"id": str(target.id), "role": target.role.value,
        "permissions": sorted(requested)}


@router.get("/admin/health")
def admin_health(admin: AdminDashboard, db: Session = Depends(get_db)):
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
def admin_integrations(admin: AdminIntegrationsRead, db: Session = Depends(get_db)):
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
    production_env = cfg.app_env.lower() == "production"
    paydunya_configured = all((_secret_is_set(cfg.paydunya_master_key),
                               _secret_is_set(cfg.paydunya_private_key),
                               _secret_is_set(cfg.paydunya_token),
                               cfg.paydunya_currency == "XOF",
                               cfg.paydunya_mode in {"test", "live"},
                               cfg.paydunya_mode != "live" or cfg.paydunya_live_enabled))
    paydunya_environment = "sandbox" if cfg.paydunya_mode == "test" else "live"
    rows = db.scalars(select(AdminAuditLog).where(
        AdminAuditLog.action == "integration.check").order_by(
            AdminAuditLog.created_at.desc()).limit(100)).all()
    history: dict[str, list[dict]] = {}
    for row in rows:
        if row.target_id not in {"supabase_auth", "auth_email", "auth_whatsapp", "twilio_whatsapp",
                                 "postgres", "rls", "paydunya", "yengapay"}:
            continue
        result = row.new_value or {}
        history.setdefault(row.target_id, []).append({
            "status": result.get("status", "unknown"),
            "checked_at": row.created_at.isoformat() if row.created_at else None,
            "message": result.get("message", "Résultat de vérification indisponible."),
        })

    def service_status(service_id: str, configured: bool,
                       fallback_status: str | None = None) -> tuple[str, dict | None]:
        latest = history.get(service_id, [None])[0]
        if latest:
            return latest["status"], latest
        return (fallback_status or ("configured" if configured else "not_configured")), None

    services = []

    def add_service(service_id: str, name: str, configured: bool,
                    configuration_source: str | None, test_available: bool,
                    details: str, environment: str | None = None,
                    fallback_status: str | None = None):
        status, latest = service_status(service_id, configured, fallback_status)
        services.append({"id": service_id, "name": name, "configured": configured,
            "status": status, "configuration_source": configuration_source,
            "test_available": test_available, "details": details,
            "environment": environment, "last_check": latest,
            "history": history.get(service_id, [])[:5]})

    add_service("supabase_auth", "Supabase Auth · JWKS", supabase_configured,
        "variables d’environnement du backend", supabase_configured and not production_env,
        "Vérification du point public JWKS et du format des clés. Ne teste pas une connexion utilisateur, le MFA ni la récupération de compte.")
    add_service("auth_email", "Confirmation et récupération par e-mail", False,
        "réglages Auth du projet Supabase", False,
        "L’application utilise Supabase Auth pour les liens de confirmation et de récupération. Le SMTP externe et les essais d’envoi doivent être vérifiés dans Supabase Auth; aucun résultat d’envoi n’est disponible depuis cette console.",
        fallback_status="manual_review_required")
    add_service("auth_whatsapp", "Code de vérification WhatsApp", False,
        "réglages Phone du projet Supabase et fournisseur Twilio", False,
        "Le client CIME sait demander et vérifier un code WhatsApp via Supabase Auth. Le fournisseur n’est pas attesté ici; configurer Twilio côté Supabase puis tester la réception sur téléphone avant le pilote.",
        fallback_status="manual_review_required")
    twilio_configured = twilio_whatsapp_configured(cfg)
    add_service("twilio_whatsapp", "WhatsApp Twilio · Sandbox", twilio_configured,
        "variables d’environnement du backend STAGING", bool(twilio_configured and not production_env),
        "Envoi d’un message fixe réservé aux administrateurs autorisés et aux cinq destinataires Sandbox configurés au maximum. Les messages entrants et rappels d’état exigent une signature Twilio valide; les événements sont consignés sans numéro ni contenu. Une réponse API ne prouve pas la livraison; le statut callback et un échange réel restent à valider.",
        environment="sandbox", fallback_status="manual_review_required")
    is_postgres = bool(db.bind and db.bind.dialect.name == "postgresql")
    add_service("postgres", "PostgreSQL · backend", is_postgres,
        "DATABASE_URL du backend", not production_env,
        "La vérification exécute SELECT 1 sur la base utilisée par ce backend. Elle ne révèle ni l’hôte ni les identifiants.")
    add_service("rls", "Supabase · politiques RLS", is_postgres,
        "catalogue PostgreSQL de l’environnement courant", is_postgres and not production_env,
        "Vérifie RLS sur les tables métier sensibles. La présence de politiques ne prouve pas leur sûreté ni l’isolation entre deux comptes; un test d’accès croisé reste requis.")
    add_service("paydunya", "PayDunya", bool(paydunya_configured),
        "variables d’environnement du backend", bool(paydunya_configured and cfg.paydunya_mode == "test"
            and cfg.app_env.lower() != "production"),
        "Le test de connexion Sandbox effectue uniquement une lecture de statut avec un jeton synthétique; il ne crée aucune facture. Les tests de paiement complet doivent utiliser des factures Sandbox dédiées.",
        paydunya_environment)
    add_service("yengapay", "YengaPay (historique)", bool(yenga_configured),
        "variables d’environnement du backend", bool(yenga_configured and yenga_sandbox and not production_env),
        "Compatibilité de rapprochement des transactions historiques uniquement; les nouveaux paiements passent par PayDunya.",
        "sandbox" if yenga_sandbox else "production_or_custom")
    add_service("support", "Contact d’assistance", bool(
        db.get(PlatformSetting, "support_email") or
        db.get(PlatformSetting, "support_whatsapp_number")),
        "paramètres de plateforme (base de données)", False,
        "Les coordonnées publiques d’assistance sont stockées côté plateforme. Il n’existe pas encore de système de tickets.")
    add_service("notifications", "Notifications", False, None, False,
        "Les notifications générales du produit ne sont pas intégrées. Les confirmations Auth par e-mail et codes WhatsApp sont suivis dans leurs cartes dédiées.")
    services[-1]["status"] = "not_implemented"
    add_service("announcements", "Annonces administratives", False, None, False,
        "Aucun système d’annonces administratives n’est intégré.")
    services[-1]["status"] = "not_implemented"
    add_service("backups", "Sauvegardes et restauration", False, None, False,
        "Aucun flux automatisé de sauvegarde, contrôle d’intégrité ou restauration isolée n’est piloté par CIME.")
    return {"checked_at": datetime.now(timezone.utc).isoformat(), "services": services,
        "security_review": {"mfa_status": "manual_review_required",
            "mfa_message": "La configuration MFA et la protection contre les mots de passe compromis doivent être contrôlées dans Supabase Auth; elles ne sont pas accessibles par le point JWKS public."}}


@router.post("/admin/integrations/{service}/check")
async def check_integration(service: str, admin: AdminIntegrationsRead,
                           db: Session = Depends(get_db)):
    checked_at = datetime.now(timezone.utc).isoformat()
    status, message = "unavailable", "Le contrôle n’a pas pu aboutir."
    try:
        cfg = settings()
        if cfg.app_env.lower() == "production":
            status, message = "degraded", "Les contrôles actifs de cette console sont désactivés en Production."
        elif service == "twilio_whatsapp":
            if not twilio_whatsapp_configured(cfg):
                status, message = "not_configured", "Configurez les variables Twilio Sandbox et au moins un destinataire autorisé dans l’environnement STAGING. Aucun secret ne doit être ajouté au frontend."
            else:
                status, message = "configured", "Configuration STAGING détectée. Ce contrôle n’envoie aucun message; utilisez le point d’essai admin pour demander un message Sandbox, puis confirmez sa réception et ses callbacks."
        elif service == "supabase_auth":
            if not (cfg.supabase_url.startswith("https://") and
                    "your-project-ref" not in cfg.supabase_url):
                status, message = "not_configured", "L’URL HTTPS du projet Supabase n’est pas configurée."
            else:
                endpoint = cfg.supabase_url.rstrip("/") + "/auth/v1/.well-known/jwks.json"
                async with httpx.AsyncClient(timeout=6, follow_redirects=False) as client:
                    response = await client.get(endpoint, headers={"Accept": "application/json"})
                try:
                    jwks = response.json() if response.status_code == 200 else None
                except ValueError:
                    jwks = None
                keys = jwks.get("keys") if isinstance(jwks, dict) else None
                if not isinstance(keys, list) or not keys or any(
                        not isinstance(key, dict) or not key.get("kty") or not key.get("kid")
                        for key in keys):
                    status, message = "unavailable", "Le point JWKS n’a pas répondu avec une liste de clés valide."
                else:
                    status, message = "connection_verified", "Le point public JWKS répond avec un format valide. Cela ne vérifie ni la connexion utilisateur, ni le MFA, ni la récupération de compte."
        elif service == "postgres":
            db.execute(text("SELECT 1")).scalar_one()
            if not db.bind or db.bind.dialect.name != "postgresql":
                status, message = "degraded", "La base répond à SELECT 1, mais le moteur courant n’est pas PostgreSQL."
            else:
                status, message = "connection_verified", "Connexion PostgreSQL vérifiée par SELECT 1; aucune donnée métier n’a été lue et l’hôte n’est pas affiché."
        elif service == "rls":
            if not db.bind or db.bind.dialect.name != "postgresql":
                status, message = "degraded", "Contrôle RLS indisponible : l’environnement courant n’est pas PostgreSQL."
            else:
                table_rows = db.execute(text("""
                    SELECT tablename, rowsecurity
                    FROM pg_tables
                    JOIN pg_class ON pg_class.relname = pg_tables.tablename
                    JOIN pg_namespace ON pg_namespace.oid = pg_class.relnamespace
                    WHERE pg_tables.schemaname = 'public'
                      AND pg_namespace.nspname = 'public'
                      AND tablename IN ('profiles','workspaces','workspace_members','products',
                        'sales','sale_items','purchases','purchase_items','expenses','subscriptions',
                        'subscription_payments','subscription_plans','platform_settings',
                        'admin_audit_log','admin_permission_grants','revoked_auth_sessions',
                        'payment_provider_settings')
                """)).mappings().all()
                policy_rows = db.execute(text("""
                    SELECT tablename, count(*) AS policy_count
                    FROM pg_policies WHERE schemaname = 'public'
                    GROUP BY tablename
                """)).mappings().all()
                policies = {row["tablename"]: int(row["policy_count"]) for row in policy_rows}
                expected = {"profiles", "workspaces", "workspace_members", "products", "sales",
                    "sale_items", "purchases", "purchase_items", "expenses", "subscriptions",
                    "subscription_payments", "subscription_plans", "platform_settings",
                    "admin_audit_log", "admin_permission_grants", "revoked_auth_sessions",
                    "payment_provider_settings"}
                by_name = {row["tablename"]: bool(row["rowsecurity"]) for row in table_rows}
                missing_tables = sorted(expected - set(by_name))
                rls_off = sorted(name for name, enabled in by_name.items() if not enabled)
                no_policy = sorted(name for name in expected & set(by_name)
                                   if policies.get(name, 0) == 0)
                if missing_tables or rls_off or no_policy:
                    status = "degraded"
                else:
                    status = "connection_verified"
                message = (f"RLS activé sur {len(by_name) - len(rls_off)}/{len(expected)} tables attendues. "
                    f"Tables absentes : {len(missing_tables)}; RLS désactivé : {len(rls_off)}; "
                    f"sans politique explicite : {len(no_policy)} ({', '.join(no_policy[:6])}). "
                    "Sans politique, l’accès via Data API est refusé par défaut. "
                    "Ce contrôle ne prouve pas l’isolation entre utilisateurs; un test d’accès croisé reste requis.")
        elif service == "paydunya":
            if cfg.app_env.lower() == "production" or cfg.paydunya_mode != "test":
                status, message = "degraded", "Vérification réseau refusée : seuls APP_ENV non-production et PayDunya Sandbox sont autorisés ici."
            elif not all((_secret_is_set(cfg.paydunya_master_key),
                          _secret_is_set(cfg.paydunya_private_key),
                          _secret_is_set(cfg.paydunya_token), cfg.paydunya_currency == "XOF") ):
                status, message = "not_configured", "Clés Sandbox absentes ou devise XOF non confirmée; aucun appel n’a été effectué."
            else:
                from app.paydunya import check_sandbox_connection
                result = await check_sandbox_connection(cfg)
                status, message = result["status"], result["message"]
        elif service == "yengapay":
            if not all((_secret_is_set(cfg.yengapay_api_key), cfg.yengapay_organization_id,
                        cfg.yengapay_project_id)):
                status, message = "not_configured", "Les identifiants de l’intégration historique ne sont pas configurés."
            elif not cfg.yengapay_base_url.startswith("https://api.sandbox.yengapay.com/"):
                status, message = "degraded", "Le test est réservé à l’endpoint YengaPay Sandbox; aucun appel Production n’a été effectué."
            else:
                yenga_url = urlparse(cfg.yengapay_base_url)
                if (yenga_url.scheme != "https" or yenga_url.hostname not in
                        ("api.sandbox.yengapay.com", "api.yengapay.com") or
                        yenga_url.path.rstrip("/") != "/api/v1" or yenga_url.username or
                        yenga_url.password or yenga_url.query or yenga_url.fragment):
                    status, message = "degraded", "L’hôte YengaPay configuré n’est pas un endpoint officiel autorisé."
                else:
                    endpoint = f"{cfg.yengapay_base_url.rstrip('/')}/groups/{cfg.yengapay_organization_id}/project/current/{cfg.yengapay_project_id}"
                    headers = {"x-api-key": cfg.yengapay_api_key.get_secret_value(), "Accept": "application/json"}
                    async with httpx.AsyncClient(timeout=8, follow_redirects=False) as client:
                        response = await client.get(endpoint, headers=headers)
                    status, message = (("connection_verified", "L’API YengaPay a confirmé l’accès au projet; aucun paiement n’a été créé.")
                        if response.status_code == 200 else
                        ("unavailable", f"YengaPay a répondu HTTP {response.status_code}; aucun paiement n’a été créé."))
        else:
            status, message = "not_configured", "Aucun contrôle actif n’est disponible pour ce service; voir les détails et les validations externes."
    except ValidationError:
        status, message = "degraded", "La configuration du service est invalide; aucun secret ni détail de configuration n’est exposé."
    except httpx.HTTPError:
        status, message = "unavailable", "Le service n’a pas répondu dans le délai prévu; aucun corps de réponse ni identifiant secret n’est conservé."
    except SQLAlchemyError:
        db.rollback()
        status, message = "unavailable", "La requête de contrôle PostgreSQL a échoué; les détails sensibles de connexion ne sont pas conservés."
    except Exception:
        db.rollback()
        status, message = "unavailable", "Le contrôle a échoué; les détails techniques sensibles ne sont pas conservés."

    # Keep a bounded, secret-free history in the existing admin audit ledger.
    db.rollback()
    db.add(AdminAuditLog(actor_id=admin.id, action="integration.check", target_id=service[:80],
        justification="Vérification d’intégration demandée depuis la Salle de Supercontrôle.",
        new_value={"status": status, "message": message[:350]}))
    db.commit()
    return {"service": service, "status": status, "checked_at": checked_at, "message": message}


@router.get("/admin/subscriptions")
def list_subscriptions(admin: AdminSubscriptionsRead, db: Session = Depends(get_db), limit: int = 100):
    limit = max(1, min(limit, 500))
    rows = db.execute(select(Subscription, Profile).join(Profile, Profile.id == Subscription.user_id)
        .order_by(Subscription.created_at.desc()).limit(limit)).all()
    return [{"id": str(sub.id), "user_id": str(user.id), "full_name": user.full_name,
        "phone_number": user.phone_number, "plan_code": sub.plan_code,
        "workspace_id": str(sub.workspace_id) if sub.workspace_id else None,
        "status": sub.status.value, "started_at": sub.started_at,
        "expires_at": sub.expires_at, "grace_days": sub.grace_days,
        "created_at": sub.created_at} for sub, user in rows]


@router.get("/admin/audit-log")
def list_admin_audit_log(admin: AdminAuditRead, db: Session = Depends(get_db), limit: int = 100):
    limit = max(1, min(limit, 500))
    rows = db.execute(select(AdminAuditLog, Profile.full_name).outerjoin(
        Profile, Profile.id == AdminAuditLog.actor_id)
        .order_by(AdminAuditLog.created_at.desc()).limit(limit)).all()
    return [{"id": str(log.id), "actor_id": str(log.actor_id) if log.actor_id else None,
        "actor_name": actor_name, "action": log.action, "target_id": log.target_id,
        "justification": log.justification, "old_value": log.old_value,
        "new_value": log.new_value, "created_at": log.created_at}
        for log, actor_name in rows]


@router.get("/admin/support/contact")
def admin_support_contact(admin: AdminPlatformRead, db: Session = Depends(get_db)):
    number_setting = db.get(PlatformSetting, "support_whatsapp_number")
    email_setting = db.get(PlatformSetting, "support_email")
    number = number_setting.value if number_setting and number_setting.value else None
    email = email_setting.value if email_setting and email_setting.value else None
    return {"configured": number is not None or email is not None,
        "whatsapp_number": number, "email": email}


@router.put("/admin/support/contact")
def update_admin_support_contact(payload: SupportContactUpdate,
        admin: AdminSupportContactManage, db: Session = Depends(get_db)):
    fields = payload.model_fields_set
    if not fields.intersection({"whatsapp_number", "email"}):
        raise HTTPException(422, {"code": "support_contact_empty_update",
            "message": "Indiquez au moins un contact à modifier."})
    now = datetime.now(timezone.utc)
    for field, key, action, label in (
        ("whatsapp_number", "support_whatsapp_number", "platform.support_whatsapp.updated", "WhatsApp"),
        ("email", "support_email", "platform.support_email.updated", "e-mail"),
    ):
        if field not in fields:
            continue
        value = getattr(payload, field)
        setting = db.scalar(select(PlatformSetting).where(
            PlatformSetting.key == key).with_for_update())
        old_value = setting.value if setting and setting.value else None
        if value is None:
            if setting is not None:
                db.delete(setting)
        elif setting is None:
            db.add(PlatformSetting(key=key, value=value, updated_by=admin.id,
                updated_at=now))
        else:
            setting.value = value
            setting.updated_by = admin.id
            setting.updated_at = now
        if old_value != value:
            db.add(AdminAuditLog(actor_id=admin.id, action=action,
                target_id=key,
                justification=f"Configuration du contact d’assistance {label}.",
                old_value={field: old_value} if old_value else None,
                new_value={field: value} if value else None))
    db.commit()
    return admin_support_contact(admin, db)


@router.get("/admin/activity-settings")
def admin_activity_settings(admin: AdminPlatformRead, db: Session = Depends(get_db)):
    setting = db.get(PlatformSetting, "operation_cancellation_window_hours")
    try:
        hours = int(setting.value) if setting else 10
    except (TypeError, ValueError):
        hours = 10
    if hours < 1 or hours > 72:
        hours = 10
    return {"cancellation_window_hours": hours,
        "default_cancellation_window_hours": 10, "maximum_hours": 72}


@router.put("/admin/activity-settings")
def update_admin_activity_settings(payload: CancellationWindowUpdate,
        admin: AdminActivitySettingsManage, db: Session = Depends(get_db)):
    setting = db.scalar(select(PlatformSetting).where(
        PlatformSetting.key == "operation_cancellation_window_hours").with_for_update())
    old_hours = setting.value if setting else "10 (défaut)"
    now = datetime.now(timezone.utc)
    if setting is None:
        setting = PlatformSetting(key="operation_cancellation_window_hours",
            value=str(payload.hours), updated_by=admin.id, updated_at=now)
        db.add(setting)
    else:
        setting.value = str(payload.hours)
        setting.updated_by = admin.id
        setting.updated_at = now
    db.add(AdminAuditLog(actor_id=admin.id, action="platform.cancellation_window.updated",
        target_id="operation_cancellation_window_hours",
        justification=payload.justification.strip(), old_value={"hours": old_hours},
        new_value={"hours": payload.hours}))
    db.commit()
    return {"cancellation_window_hours": payload.hours,
        "default_cancellation_window_hours": 10, "maximum_hours": 72}


_LEGAL_DOCUMENTS = {
    "terms": ("Conditions d’utilisation", "legal_terms_fr"),
    "privacy": ("Politique de confidentialité", "legal_privacy_fr"),
}


def _legal_document_payload(kind: str, db: Session, *, include_draft: bool = False) -> dict:
    document = _LEGAL_DOCUMENTS.get(kind)
    if document is None:
        raise HTTPException(404, {"code": "legal_document_not_found",
            "message": "Document juridique introuvable."})
    title, key = document
    setting = db.get(PlatformSetting, key)
    content = (setting.value if setting else
        DEFAULT_LEGAL_DOCUMENTS[kind]["content"] if include_draft else None)
    return {"kind": kind, "title": title, "content": content,
        "updated_at": setting.updated_at if setting else None}


@router.get("/legal-documents/{kind}")
def public_legal_document(kind: str, db: Session = Depends(get_db)):
    """Expose only published legal text; never exposes platform secrets."""
    return _legal_document_payload(kind, db)


@router.get("/admin/legal-documents")
def admin_legal_documents(admin: AdminPlatformRead, db: Session = Depends(get_db)):
    return {"documents": [_legal_document_payload(kind, db, include_draft=True)
        for kind in _LEGAL_DOCUMENTS]}


@router.put("/admin/legal-documents/{kind}")
def update_admin_legal_document(kind: str, payload: LegalDocumentUpdate,
        admin: AdminLegalManage, db: Session = Depends(get_db)):
    document = _LEGAL_DOCUMENTS.get(kind)
    if document is None:
        raise HTTPException(404, {"code": "legal_document_not_found",
            "message": "Document juridique introuvable."})
    _, key = document
    setting = db.scalar(select(PlatformSetting).where(
        PlatformSetting.key == key).with_for_update())
    old_value = setting.value if setting else None
    now = datetime.now(timezone.utc)
    if setting is None:
        setting = PlatformSetting(key=key, value=payload.content,
            updated_by=admin.id, updated_at=now)
        db.add(setting)
    else:
        setting.value = payload.content
        setting.updated_by = admin.id
        setting.updated_at = now
    db.add(AdminAuditLog(actor_id=admin.id, action="platform.legal_document.updated",
        target_id=kind, justification=f"Mise à jour du document juridique {kind}.",
        old_value={"content": old_value} if old_value is not None else None,
        new_value={"title": payload.title, "content": payload.content}))
    db.commit()
    db.refresh(setting)
    return {"kind": kind, "title": payload.title, "content": setting.value,
        "updated_at": setting.updated_at}


def _paydunya_credentials_configured(cfg) -> bool:
    return all((_secret_is_set(cfg.paydunya_master_key),
                _secret_is_set(cfg.paydunya_private_key),
                _secret_is_set(cfg.paydunya_token),
                cfg.paydunya_mode in {"test", "live"},
                cfg.paydunya_mode != "live" or cfg.paydunya_live_enabled,
                cfg.paydunya_currency == "XOF"))


def _last_payment_provider_toggle(db: Session) -> AdminAuditLog | None:
    return db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "payment_provider.new_payments_toggled",
        AdminAuditLog.target_id == "paydunya",
    ).order_by(AdminAuditLog.created_at.desc(), AdminAuditLog.id.desc()).limit(1))


def _payment_provider_enabled_for_environment(row, cfg,
        last_toggle: AdminAuditLog | None) -> bool:
    if cfg is None:
        return False
    if cfg.app_env.lower() == "production" and cfg.paydunya_mode != "live":
        return False
    stored_enabled = row.enabled if row is not None else (
        cfg.paydunya_mode == "test" and cfg.app_env.lower() != "production")
    if not stored_enabled:
        return False
    if cfg.paydunya_mode == "live":
        value = last_toggle.new_value if last_toggle is not None else None
        return bool(isinstance(value, dict)
            and value.get("environment") == "live"
            and value.get("enabled_for_new_payments") is True)
    return True


@router.get("/admin/payment-provider")
def admin_payment_provider(admin: AdminPaymentProviderRead, db: Session = Depends(get_db)):
    """Expose safe operational status only; provider secrets never leave the backend."""
    row = db.get(PaymentProviderSetting, 1)
    provider = row.provider if row is not None else "paydunya"
    try:
        cfg = settings()
        configured = _paydunya_credentials_configured(cfg)
    except ValidationError:
        cfg = None
        configured = False
    last_toggle = _last_payment_provider_toggle(db)
    enabled = _payment_provider_enabled_for_environment(row, cfg, last_toggle)
    environment = ("sandbox" if cfg.paydunya_mode == "test" else "live") if cfg else "unknown"
    live_credentials_configured = bool(
        cfg and cfg.paydunya_mode == "live" and configured)
    live_mode_enabled = bool(
        cfg and cfg.paydunya_mode == "live" and cfg.paydunya_live_enabled and enabled)
    if not cfg or not configured:
        live_block_reason = "La configuration de l’environnement et des identifiants doit être validée côté serveur."
    elif cfg.paydunya_mode != "live":
        live_block_reason = (
            "Le mode Live reste inactif par défaut; il exige PAYDUNYA_MODE=live, "
            "PAYDUNYA_LIVE_ENABLED=true et une activation distincte dans la console.")
    elif not enabled:
        live_block_reason = (
            "Le mode Live est configuré côté serveur, mais les nouvelles demandes "
            "restent désactivées dans la console Super Administrateur.")
    else:
        live_block_reason = None
    payment_counts = {status.value: 0 for status in PaymentStatus}
    for status, count in db.execute(select(
            SubscriptionPayment.status, func.count(SubscriptionPayment.id))
            .where(SubscriptionPayment.payment_method == "paydunya")
            .group_by(SubscriptionPayment.status)).all():
        payment_counts[status.value] = count
    last_verified_at = db.scalar(select(func.max(AdminAuditLog.created_at)).where(
        AdminAuditLog.action == "payment.paydunya_verified"))
    last_authenticated_ipn_at = db.scalar(select(func.max(AdminAuditLog.created_at)).where(
        AdminAuditLog.action == "payment.paydunya_ipn_received"))
    return {
        "provider": provider,
        "active_provider": provider if enabled else None,
        "enabled_for_new_payments": enabled,
        "environment": environment,
        "currency": "XOF",
        "credentials_configured": configured,
        "live_mode_supported": True,
        "live_mode_enabled": live_mode_enabled,
        "live_credentials_configured": live_credentials_configured,
        "live_mode_block_reason": live_block_reason,
        "callback_configuration": {
            "ipn_https_configured": _https_url_is_configured(
                cfg.paydunya_callback_url if cfg else None),
            "return_https_configured": _https_url_is_configured(
                cfg.paydunya_return_url if cfg else None),
            "cancel_https_configured": _https_url_is_configured(
                cfg.paydunya_cancel_url if cfg else None),
            "public_reachability_verified": False,
        },
        "payment_counts": {"total": sum(payment_counts.values()), **payment_counts},
        "last_verified_payment_at": last_verified_at,
        "last_authenticated_ipn_at": last_authenticated_ipn_at,
        "connection_status": "not_checked" if configured else "configuration_missing_or_invalid",
        "last_checked_at": None,
        "configuration_source": "secrets de l’environnement serveur; modification hors interface admin",
        "payment_methods_status": "provider_managed_unverified",
        "payment_methods_message": "Les moyens de paiement réellement disponibles dépendent du compte marchand et s’affichent dans le checkout PayDunya; aucune méthode n’a été vérifiée auprès du fournisseur dans cette console.",
        "legacy_providers": [{"provider": "yengapay", "new_payments_enabled": False,
                              "purpose": "historique et rapprochement uniquement"}],
        "updated_at": row.updated_at if row is not None else None,
        "updated_by": str(row.updated_by) if row and row.updated_by else None,
    }


@router.put("/admin/payment-provider")
def update_admin_payment_provider(payload: PaymentProviderSettingUpdate,
        admin: SuperAdminProfile, db: Session = Depends(get_db)):
    cfg = None
    try:
        cfg = settings()
    except ValidationError as exc:
        if payload.enabled:
            raise HTTPException(409, {"code": "payment_provider_not_configured",
                "message": "La configuration PayDunya n’est pas valide côté serveur; aucune activation n’a été enregistrée."}) from exc
    if payload.enabled:
        if cfg is None:
            raise HTTPException(409, {"code": "payment_provider_not_configured",
                "message": "La configuration PayDunya n’est pas valide côté serveur; aucune activation n’a été enregistrée."})
        if not _paydunya_credentials_configured(cfg):
            raise HTTPException(409, {"code": "payment_provider_not_configured",
                "message": "Les identifiants PayDunya ou la devise XOF ne sont pas configurés; aucune activation n’a été enregistrée."})
        if cfg.app_env.lower() == "production" and cfg.paydunya_mode != "live":
            raise HTTPException(409, {"code": "live_payments_not_configured",
                "message": "En production, configurez et validez PayDunya Live côté serveur avant l’activation."})
        if cfg.app_env.lower() != "production" and cfg.paydunya_mode != "test":
            raise HTTPException(409, {"code": "live_payments_production_only",
                "message": "PayDunya Live ne peut pas être activé hors de la production."})
    row = db.scalar(select(PaymentProviderSetting).where(
        PaymentProviderSetting.id == 1).with_for_update())
    last_toggle = _last_payment_provider_toggle(db)
    old_enabled = _payment_provider_enabled_for_environment(row, cfg, last_toggle)
    toggle_at = datetime.now(timezone.utc)
    if row is None:
        row = PaymentProviderSetting(id=1, provider="paydunya", enabled=payload.enabled,
                                     updated_by=admin.id)
        db.add(row)
    else:
        row.enabled = payload.enabled
        row.updated_by = admin.id
        row.updated_at = toggle_at
    db.add(AdminAuditLog(actor_id=admin.id,
        action="payment_provider.new_payments_toggled", target_id="paydunya",
        justification="Activation/désactivation du prestataire pour les nouvelles demandes uniquement.",
        old_value={"enabled_for_new_payments": old_enabled},
        new_value={"enabled_for_new_payments": payload.enabled,
                   "environment": ("sandbox" if cfg and cfg.paydunya_mode == "test"
                                   else "live" if cfg else "unknown")},
        created_at=toggle_at))
    db.commit()
    db.refresh(row)
    return admin_payment_provider(admin, db)


@router.get("/subscription/plans")
def subscription_plans(db: Session = Depends(get_db)):
    plans = [{key: value for key, value in plan.items() if key != "voice_minutes"}
        for plan in plan_catalog(db)]
    return {"plans": plans, "features": feature_catalog(db)}


@router.get("/subscription/me", response_model=SubscriptionMe)
def subscription_me(profile: CurrentProfile, workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "subscriptions.read")
    state = state_for_workspace(workspace.id, db)
    feature_access = [{"id": feature_id, **details,
        "plan_entitled": bool(state.plan.features.get(feature_id, False))}
        for feature_id, details in FEATURE_REGISTRY.items()]
    return {"plan": {**state.plan.__dict__, "active": True}, "status": state.status,
            "started_at": state.started_at, "expires_at": state.expires_at,
            "grace_days": state.grace_days,
            "available_features": state.available_features,
            "feature_access": feature_access,
            "quota_usage": quota_usage(profile, db, state, workspace.id)}


@router.post("/subscription/payment-requests", status_code=201)
def create_subscription_payment_request(payload: SubscriptionPaymentRequest,
        profile: CurrentProfile, workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    if not workspace.is_owner:
        raise HTTPException(403, {"code": "workspace_owner_required",
            "message": "Seul le propriétaire peut gérer l’abonnement de cet espace."})
    methods_setting = db.get(PlatformSetting, MANUAL_PAYMENT_METHODS_KEY)
    if methods_setting is not None and not _manual_payment_methods(db).get(
            payload.payment_method, {}).get("enabled"):
        raise HTTPException(409, {"code": "manual_payment_method_disabled",
            "message": "Ce moyen de dépôt n’est pas disponible actuellement."})
    locked_profile_id = db.scalar(select(Profile.id).where(Profile.id == profile.id).with_for_update())
    locked_workspace_id = db.scalar(select(Workspace.id).where(Workspace.id == workspace.id).with_for_update())
    if locked_profile_id is None or locked_workspace_id is None:
        raise HTTPException(404, "Compte introuvable.")
    row = db.scalar(select(SubscriptionPlan).where(
        SubscriptionPlan.code == payload.plan_code).with_for_update())
    plan = effective_plan(payload.plan_code, db)
    if plan is None or not plan_is_purchasable(row):
        raise HTTPException(404, "Formule indisponible.")
    state = state_for_workspace(workspace.id, db)
    if state.status in ("active", "grace_period") and state.plan.code != payload.plan_code:
        raise HTTPException(409, {"code": "plan_change_policy_unconfigured",
            "message": "Les règles de changement de formule en cours d’abonnement ne sont pas encore définies."})
    try:
        expected = price_for_duration(plan, payload.months)
    except ValueError as exc:
        raise HTTPException(422, "La durée doit correspondre à une période complète de la formule.") from exc
    if payload.amount != expected:
        raise HTTPException(422, {"code": "payment_amount_mismatch",
            "message": f"Le montant attendu pour cette formule et cette durée est {expected} FCFA."})
    if db.scalar(select(SubscriptionPayment.id).where(
            SubscriptionPayment.reference == payload.reference)):
        raise HTTPException(409, {"code": "payment_reference_exists",
            "message": "Cette référence de paiement a déjà été déclarée."})
    payment = SubscriptionPayment(user_id=profile.id, workspace_id=workspace.id,
        created_by=profile.id, amount=payload.amount,
        payment_method=payload.payment_method, reference=payload.reference,
        plan_code=payload.plan_code, months=payload.months,
        unit_price=expected // (payload.months // plan.period_months),
        plan_snapshot=plan_snapshot(plan), status=PaymentStatus.pending)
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
def my_subscription_payments(profile: CurrentProfile, workspace: ActiveWorkspace,
                              db: Session = Depends(get_db), limit: int = 50):
    require_workspace_permission(workspace, "subscriptions.read")
    limit = max(1, min(limit, 100))
    rows = db.scalars(select(SubscriptionPayment).where(
        SubscriptionPayment.workspace_id == workspace.id)
        .order_by(SubscriptionPayment.created_at.desc()).limit(limit)).all()
    return [{"id": str(row.id), "reference": row.reference, "amount": row.amount,
        "payment_method": row.payment_method, "plan_code": row.plan_code,
        "months": row.months, "status": row.status.value, "created_at": row.created_at}
        for row in rows]


@router.get("/admin/overview")
def admin_overview(admin: AdminDashboard, db: Session = Depends(get_db)):
    users = db.scalar(select(func.count()).select_from(Profile)) or 0
    active_subs = db.scalar(select(func.count()).select_from(Subscription).where(
        Subscription.status == SubscriptionStatus.active)) or 0
    paid = db.scalar(select(func.coalesce(func.sum(SubscriptionPayment.amount), 0)).where(
        SubscriptionPayment.status == PaymentStatus.verified)) or 0
    return {"users_total": users, "subscriptions_active": active_subs,
            "verified_payments_fcfa": int(paid)}


@router.get("/admin/users")
def list_users(admin: AdminUsersRead, db: Session = Depends(get_db), limit: int = 100):
    limit = max(1, min(limit, 500))
    rows = db.scalars(select(Profile).order_by(Profile.created_at.desc()).limit(limit)).all()
    # Auth identities (including email-only accounts) live in Supabase Auth,
    # not in the local profile table. Enrich the bounded profile page in one
    # server-side request; never expose the service-role key to the console.
    auth_identities: dict[str, dict[str, str | None]] = {}
    cfg = settings()
    if rows and cfg.supabase_service_role_key:
        key = cfg.supabase_service_role_key.get_secret_value()
        try:
            headers = {"apikey": key, "Authorization": f"Bearer {key}"}
            profile_ids = {str(row.id) for row in rows}
            # Read all Auth pages needed to match the bounded CIME profile page.
            # A cap prevents unexpectedly large scans on large accounts.
            for page in range(1, 21):
                response = httpx.get(
                    f"{cfg.supabase_url.rstrip('/')}/auth/v1/admin/users",
                    headers=headers, params={"page": page, "per_page": 1000},
                    timeout=10)
                response.raise_for_status()
                auth_users = response.json().get("users", [])
                for user in auth_users:
                    user_id = user.get("id")
                    if user_id:
                        auth_identities[str(user_id)] = {
                            "email": user.get("email"),
                            "phone": user.get("phone"),
                        }
                if profile_ids.issubset(auth_identities) or len(auth_users) < 1000:
                    break
        except (httpx.HTTPError, ValueError, AttributeError):
            auth_identities = {}
    return [{"id": str(row.id),
             "phone_number": row.phone_number or auth_identities.get(str(row.id), {}).get("phone"),
             "email": auth_identities.get(str(row.id), {}).get("email"),
             "auth_identity_found": str(row.id) in auth_identities,
             "full_name": row.full_name, "role": row.role.value,
             "created_at": row.created_at} for row in rows]


class ProspectingActivityCreate(BaseModel):
    key: str = Field(min_length=2, max_length=48, pattern=r"^[a-z0-9][a-z0-9_-]*$")
    name: str = Field(min_length=2, max_length=120)
    language: str = Field(default="fr", max_length=24)
    target_profile: dict = Field(default_factory=dict)
    offers: list[dict] = Field(default_factory=list)
    source_urls: list[str] = Field(default_factory=list)
    knowledge_text: str = Field(default="", max_length=12000)
    daily_new_limit: int = Field(default=10, ge=0, le=1000)
    channel_label: str = Field(default="Non configuré", max_length=80)
    role_labels: dict[str, str] | None = None
    role_permissions: dict[str, list[str]] | None = None


class ProspectingActivityUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    status: str | None = None
    language: str | None = Field(default=None, max_length=24)
    target_profile: dict | None = None
    offers: list[dict] | None = None
    source_urls: list[str] | None = None
    knowledge_text: str | None = Field(default=None, max_length=12000)
    daily_new_limit: int | None = Field(default=None, ge=0, le=1000)
    channel_label: str | None = Field(default=None, max_length=80)
    role_labels: dict[str, str] | None = None
    role_permissions: dict[str, list[str]] | None = None


def _prospecting_activity_data(activity: ProspectingActivity) -> dict:
    return {"id": str(activity.id), "workspace_id": str(activity.workspace_id),
        "key": activity.key, "name": activity.name, "status": activity.status,
        "language": activity.language, "target_profile": activity.target_profile,
        "offers": activity.offers, "source_urls": activity.source_urls,
        "knowledge_text": activity.knowledge_text, "daily_new_limit": activity.daily_new_limit,
        "channel_label": activity.channel_label, "mode": activity.mode,
        "role_labels": activity.role_labels, "role_permissions": activity.role_permissions,
        "created_at": activity.created_at, "updated_at": activity.updated_at}


def _validate_prospecting_roles(role_labels: dict | None, role_permissions: dict | None) -> None:
    role_keys = set(ROLE_LABELS_DEFAULT)
    if role_labels is not None:
        if set(role_labels) - role_keys or any(not isinstance(value, str) or not value.strip() or len(value) > 80
                for value in role_labels.values()):
            raise HTTPException(422, "Les libellés doivent correspondre aux quatre rôles de prospection.")
    if role_permissions is not None:
        if set(role_permissions) - role_keys:
            raise HTTPException(422, "Un rôle de prospection est inconnu.")
        for permissions in role_permissions.values():
            if len(permissions) != len(set(permissions)) or set(permissions) - ACTIVITY_PERMISSIONS:
                raise HTTPException(422, "Une permission de prospection est inconnue ou répétée.")


@router.get("/admin/prospecting/activities")
def list_prospecting_activities(admin: SuperAdminProfile, db: Session = Depends(get_db)):
    return [_prospecting_activity_data(row) for row in db.scalars(
        select(ProspectingActivity).order_by(ProspectingActivity.created_at, ProspectingActivity.id)).all()]


@router.post("/admin/prospecting/activities", status_code=201)
def create_prospecting_activity(payload: ProspectingActivityCreate,
        admin: SuperAdminProfile, db: Session = Depends(get_db)):
    if db.scalar(select(ProspectingActivity.id).where(ProspectingActivity.key == payload.key)):
        raise HTTPException(409, "Cette clé d’activité existe déjà.")
    _validate_prospecting_roles(payload.role_labels, payload.role_permissions)
    _seed_workspace_catalog(db)
    if db.get(WorkspaceType, "prospecting") is None:
        db.add(WorkspaceType(code="prospecting", label="Prospection CIME", enabled=True))
        db.flush()
    workspace = Workspace(workspace_type="prospecting", name=payload.name.strip(),
                          owner_user_id=admin.id, created_by=admin.id)
    db.add(workspace)
    db.flush()
    db.add(WorkspaceMember(workspace_id=workspace.id, user_id=admin.id,
        role="admin", status="active", invited_by=admin.id, joined_at=datetime.now(timezone.utc)))
    db.add(WorkspaceSettings(workspace_id=workspace.id))
    activity = ProspectingActivity(workspace_id=workspace.id, key=payload.key,
        name=payload.name.strip(), language=payload.language,
        target_profile=payload.target_profile, offers=payload.offers,
        source_urls=payload.source_urls, knowledge_text=payload.knowledge_text,
        daily_new_limit=payload.daily_new_limit, channel_label=payload.channel_label,
        mode="draft", role_labels={**ROLE_LABELS_DEFAULT, **(payload.role_labels or {})},
        role_permissions={**ROLE_PERMISSIONS_DEFAULT, **(payload.role_permissions or {})})
    db.add(activity)
    db.flush()
    db.add(AdminAuditLog(workspace_id=workspace.id, actor_id=admin.id,
        action="prospecting.activity.created", target_id=str(activity.id),
        justification="Création d’un espace de prospection isolé.",
        new_value={"key": activity.key, "name": activity.name, "mode": activity.mode}))
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(409, "La clé ou l’espace de prospection existe déjà.") from exc
    db.refresh(activity)
    return _prospecting_activity_data(activity)


@router.patch("/admin/prospecting/activities/{activity_id}")
def update_prospecting_activity(activity_id: uuid.UUID, payload: ProspectingActivityUpdate,
        admin: SuperAdminProfile, db: Session = Depends(get_db)):
    activity = db.get(ProspectingActivity, activity_id)
    if activity is None:
        raise HTTPException(404, "Activité de prospection introuvable.")
    db.scalar(select(Workspace).where(Workspace.id == activity.workspace_id).with_for_update())
    activity = db.scalar(select(ProspectingActivity).where(
        ProspectingActivity.id == activity_id).with_for_update())
    if activity is None:
        raise HTTPException(404, "Activité de prospection introuvable.")
    values = payload.model_dump(exclude_unset=True)
    if values.get("status", activity.status) not in {"draft", "active", "paused"}:
        raise HTTPException(422, "Statut d’activité invalide.")
    if "role_labels" in values or "role_permissions" in values:
        _validate_prospecting_roles(values.get("role_labels"), values.get("role_permissions"))
        values["role_labels"] = {**(activity.role_labels or {}), **values.get("role_labels", {})}
        values["role_permissions"] = {**(activity.role_permissions or {}), **values.get("role_permissions", {})}
    previous = {key: getattr(activity, key) for key in values}
    for key, value in values.items():
        setattr(activity, key, value)
    activity.updated_at = datetime.now(timezone.utc)
    db.add(AdminAuditLog(workspace_id=activity.workspace_id, actor_id=admin.id,
        action="prospecting.activity.updated", target_id=str(activity.id),
        justification="Mise à jour de la configuration de prospection.",
        old_value=previous, new_value=values))
    db.commit()
    db.refresh(activity)
    return _prospecting_activity_data(activity)


@router.get("/admin/workspaces")
def list_workspaces_admin(admin: AdminWorkspacesRead, db: Session = Depends(get_db), limit: int = 200):
    limit = max(1, min(limit, 500))
    rows = db.execute(select(Workspace, Profile)
        .join(Profile, Profile.id == Workspace.owner_user_id)
        .where(Workspace.workspace_type != "prospecting")
        .order_by(Workspace.created_at.desc(), Workspace.id.desc())
        .limit(limit)).all()
    result = []
    now = datetime.now(timezone.utc)
    workspace_ids = [workspace.id for workspace, _owner in rows]
    active_members_by_workspace = {}
    pending_invitations_by_workspace = {}
    if workspace_ids:
        active_members_by_workspace = dict(db.execute(
            select(WorkspaceMember.workspace_id, func.count())
            .where(WorkspaceMember.workspace_id.in_(workspace_ids),
                   WorkspaceMember.status == "active")
            .group_by(WorkspaceMember.workspace_id)).all())
        pending_invitations_by_workspace = dict(db.execute(
            select(WorkspaceInvitation.workspace_id, func.count())
            .where(WorkspaceInvitation.workspace_id.in_(workspace_ids),
                   WorkspaceInvitation.status == "pending",
                   WorkspaceInvitation.expires_at > now)
            .group_by(WorkspaceInvitation.workspace_id)).all())
    for workspace, owner in rows:
        state = state_for_workspace(workspace.id, db)
        result.append({"id": str(workspace.id), "name": workspace.name,
            "type": workspace.workspace_type, "owner_user_id": str(workspace.owner_user_id),
            "owner_name": owner.full_name,
            "owner_phone": owner.phone_number,
            "active_members": active_members_by_workspace.get(workspace.id, 0),
            "pending_invitations": pending_invitations_by_workspace.get(workspace.id, 0),
            "plan_code": state.plan.code, "subscription_status": state.status,
            "max_members": state.plan.max_members,
            "owner_counts_toward_member_limit": state.plan.owner_counts_toward_member_limit})
    return result


@router.get("/admin/payments")
def list_subscription_payments(admin: AdminPaymentsRead, db: Session = Depends(get_db),
        limit: int = Query(default=100, ge=1, le=500), offset: int = Query(default=0, ge=0),
        status: PaymentStatus | None = None,
        payment_method: str | None = Query(default=None, max_length=32),
        reference: str | None = Query(default=None, max_length=120),
        workspace_id: uuid.UUID | None = None,
        created_from: datetime | None = None, created_to: datetime | None = None):
    if created_from and created_to and created_from > created_to:
        raise HTTPException(422, "created_from doit précéder created_to.")
    statement = (select(SubscriptionPayment, Profile, Workspace)
        .join(Profile, Profile.id == SubscriptionPayment.user_id)
        .outerjoin(Workspace, Workspace.id == SubscriptionPayment.workspace_id))
    if status is not None:
        statement = statement.where(SubscriptionPayment.status == status)
    if payment_method:
        statement = statement.where(SubscriptionPayment.payment_method == payment_method.strip().lower())
    if reference and reference.strip():
        statement = statement.where(SubscriptionPayment.reference.ilike(f"%{reference.strip()}%"))
    if workspace_id is not None:
        statement = statement.where(SubscriptionPayment.workspace_id == workspace_id)
    if created_from is not None:
        statement = statement.where(SubscriptionPayment.created_at >= created_from)
    if created_to is not None:
        statement = statement.where(SubscriptionPayment.created_at <= created_to)
    rows = db.execute(statement.order_by(SubscriptionPayment.created_at.desc(),
        SubscriptionPayment.id.desc())
        .offset(offset).limit(limit)).all()
    return [{"id": str(payment.id), "user_id": str(user.id),
        "full_name": user.full_name, "phone_number": user.phone_number,
        "workspace_id": str(workspace.id) if workspace else None,
        "workspace_name": workspace.name if workspace else None,
        "amount": payment.amount, "payment_method": payment.payment_method,
        "reference": payment.reference, "plan_code": payment.plan_code,
        "months": payment.months, "status": payment.status.value,
        "created_at": payment.created_at} for payment, user, workspace in rows]


@router.get("/admin/payments/{payment_id}")
def subscription_payment_detail(payment_id: uuid.UUID, admin: AdminPaymentsRead,
                                db: Session = Depends(get_db)):
    row = db.execute(select(SubscriptionPayment, Profile, Workspace)
        .join(Profile, Profile.id == SubscriptionPayment.user_id)
        .outerjoin(Workspace, Workspace.id == SubscriptionPayment.workspace_id)
        .where(SubscriptionPayment.id == payment_id)).first()
    if row is None:
        raise HTTPException(404, "Transaction introuvable.")
    payment, user, workspace = row
    audit_events = db.scalars(select(AdminAuditLog)
        .where(AdminAuditLog.target_id == str(payment.id))
        .order_by(AdminAuditLog.created_at.desc()).limit(100)).all()
    return {
        "id": str(payment.id), "reference": payment.reference,
        "provider_transaction_id": payment.provider_payment_id,
        "payment_method": payment.payment_method, "status": payment.status.value,
        "amount": payment.amount, "currency": "XOF", "months": payment.months,
        "plan_code": payment.plan_code, "plan_snapshot": payment.plan_snapshot,
        "created_at": payment.created_at,
        "subscription_id": str(payment.subscription_id) if payment.subscription_id else None,
        "verified_by": str(payment.verified_by) if payment.verified_by else None,
        "customer": {"id": str(user.id), "name": user.full_name,
                     "phone_number": user.phone_number},
        "workspace": ({"id": str(workspace.id), "name": workspace.name}
                      if workspace else None),
        "audit_events": [{"action": event.action,
            "actor_id": str(event.actor_id) if event.actor_id else None,
            "justification": event.justification, "created_at": event.created_at}
            for event in audit_events],
        "ipn_event_history_complete": False,
    }


@router.get("/admin/plans", response_model=list[PlanRead])
def list_plans(admin: AdminPlansRead, db: Session = Depends(get_db)):
    return sorted(plan_catalog(db, include_archived=True),
        key=lambda plan: (plan["sort_order"], plan["monthly_price"], plan["code"]))


@router.get("/admin/feature-registry")
def admin_feature_registry(admin: AdminPlansRead, db: Session = Depends(get_db)):
    return feature_catalog(db)


@router.get("/admin/subscription-settings")
def admin_subscription_settings(admin: AdminPlansRead):
    return {"grace_days": settings().subscription_grace_days,
        "source": "SUBSCRIPTION_GRACE_DAYS (configuration serveur)",
        "default_days": 7}


def _freeze_existing_terms(code: str, db: Session, now: datetime) -> None:
    """Freeze entitlements for existing active subscriptions and pending quotes."""
    row = db.get(SubscriptionPlan, code)
    current = effective_plan(code, db)
    if current is None:
        return
    snapshot = plan_snapshot(current)
    active_candidates = db.scalars(select(Subscription).where(
        Subscription.plan_code == code,
        Subscription.status == SubscriptionStatus.active,
        Subscription.started_at <= now,
        Subscription.plan_snapshot.is_(None)).with_for_update()).all()
    active = []
    for subscription in active_candidates:
        expires_at = subscription.expires_at
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        if expires_at + timedelta(days=subscription.grace_days) >= now:
            active.append(subscription)
    for sub in active:
        sub.plan_snapshot = snapshot
    pending = db.scalars(select(SubscriptionPayment).where(
        SubscriptionPayment.plan_code == code,
        SubscriptionPayment.status == PaymentStatus.pending,
        SubscriptionPayment.plan_snapshot.is_(None)).with_for_update()).all()
    for payment in pending:
        periods = max(1, payment.months // current.period_months)
        payment.plan_snapshot = snapshot
        if payment.months % current.period_months == 0 and payment.amount % periods == 0:
            payment.unit_price = payment.amount // periods
        else:
            payment.unit_price = effective_price(current, now)


@router.post("/admin/plans", response_model=PlanRead, status_code=201)
def create_plan(payload: PlanCreate, admin: AdminPlansManage, db: Session = Depends(get_db)):
    if db.get(SubscriptionPlan, payload.code) is not None:
        raise HTTPException(409, {"code": "plan_code_exists", "message": "Ce code de formule existe déjà."})
    unknown_features = set(payload.features) - set(FEATURE_REGISTRY)
    if unknown_features:
        raise HTTPException(422, {"code": "unknown_feature",
            "message": "La formule contient un identifiant de fonctionnalité inconnu."})
    normalized_payload = payload.model_dump()
    code = normalized_payload.pop("code")
    archived = normalized_payload.pop("archived")
    normalized_payload["features"] = dict(payload.features)
    unavailable = unavailable_plan_features(normalized_payload["features"])
    if unavailable:
        raise HTTPException(422, {"code": "feature_not_available",
            "message": "Une fonctionnalité qui n’est pas entièrement disponible ne peut pas être incluse dans une formule commercialisable.",
            "features": unavailable})
    normalized_payload["archived_at"] = datetime.now(timezone.utc) if archived else None
    if archived:
        normalized_payload["active"] = False
    row = SubscriptionPlan(code=code, **normalized_payload)
    db.add(row)
    db.add(AdminAuditLog(actor_id=admin.id, action="plan.created", target_id=code,
        justification="Création de formule via CIME ADMIN",
        old_value=None, new_value=payload.model_dump(mode="json")))
    db.commit()
    db.refresh(row)
    return next(item for item in plan_catalog(db, include_archived=True)
        if item["code"] == code)


@router.put("/admin/plans/{code}", response_model=PlanRead)
def update_plan(code: str, payload: PlanUpsert, admin: AdminPlansManage, db: Session = Depends(get_db)):
    existing = db.scalar(select(SubscriptionPlan).where(
        SubscriptionPlan.code == code).with_for_update())
    if existing is None and code not in DEFAULT_PLANS:
        raise HTTPException(404, "Formule inconnue.")
    unknown_features = set(payload.features) - set(FEATURE_REGISTRY)
    if unknown_features:
        raise HTTPException(422, {"code": "unknown_feature",
            "message": "La formule contient un identifiant de fonctionnalité inconnu."})
    base_features = DEFAULT_PLANS[code].features if code in DEFAULT_PLANS else {}
    configured_features = {**base_features, **payload.features}
    unavailable = unavailable_plan_features(configured_features)
    if unavailable:
        raise HTTPException(422, {"code": "feature_not_available",
            "message": "Une fonctionnalité qui n’est pas entièrement disponible ne peut pas être incluse dans une formule commercialisable.",
            "features": unavailable})
    old_plan = effective_plan(code, db)
    old_value = ({**plan_snapshot(old_plan),
        "active": existing.active if existing is not None else True}
        if old_plan else None)
    now = datetime.now(timezone.utc)
    _freeze_existing_terms(code, db, now)
    row = db.get(SubscriptionPlan, code)
    normalized_payload = payload.model_dump(exclude={"archived"})
    if existing is not None:
        # Preserve seat policy when an older console posts a plan payload that
        # predates these optional fields. Explicit nulls still clear it.
        for key in ("max_members", "owner_counts_toward_member_limit", "vigie_quotas"):
            if key not in payload.model_fields_set:
                normalized_payload.pop(key, None)
    normalized_payload["features"] = configured_features
    normalized_payload["archived_at"] = now if payload.archived else None
    if payload.archived:
        normalized_payload["active"] = False
    if row is None:
        row = SubscriptionPlan(code=code, **normalized_payload)
        db.add(row)
    else:
        for key, value in normalized_payload.items():
            setattr(row, key, value)
    seat_changed = bool({"max_members", "owner_counts_toward_member_limit"} & payload.model_fields_set)
    db.add(AdminAuditLog(actor_id=admin.id,
        action="plan.member_quota.updated" if seat_changed else "plan.updated", target_id=code,
        justification="Mise à jour du quota global de membres via CIME ADMIN"
            if seat_changed else "Mise à jour de formule via CIME ADMIN",
        old_value=old_value, new_value=payload.model_dump(mode="json")))
    db.commit()
    db.refresh(row)
    return next(item for item in plan_catalog(db, include_archived=True)
        if item["code"] == code)


def _vigie_runtime_public(row: VigieRuntimeConfig | None) -> dict:
    if row is None:
        provider = "local_rules"
        enabled = False
        model = DEFAULT_VIGIE_MODEL
        daily = monthly = 0
        updated_at = updated_by = None
    else:
        provider = row.provider
        enabled = row.enabled
        model = effective_vigie_model(row.model)
        daily, monthly = row.global_text_daily, row.global_text_monthly
        updated_at, updated_by = row.updated_at, row.updated_by
    credentials_ready = bool(os.getenv("CLOUDFLARE_ACCOUNT_ID")
                             and os.getenv("CLOUDFLARE_API_TOKEN"))
    provider_ready = provider == "local_rules" or credentials_ready
    return {
        "enabled": enabled,
        "provider": provider,
        "model": model,
        "global_text_daily": daily,
        "global_text_monthly": monthly,
        "credentials_configured": credentials_ready if provider == "cloudflare_workers_ai" else False,
        "status": "disabled" if not enabled else "ready" if provider_ready else "provider_not_configured",
        # This value is also stored in AdminAuditLog JSONB; serialize it before commit.
        "updated_at": updated_at.isoformat() if updated_at else None,
        "updated_by": str(updated_by) if updated_by else None,
    }


@router.get("/admin/vigie/config")
def admin_vigie_config(admin: SuperAdminProfile, db: Session = Depends(get_db)):
    """Return only non-secret runtime provider and quota settings."""
    return _vigie_runtime_public(db.get(VigieRuntimeConfig, 1))


@router.put("/admin/vigie/config")
def update_admin_vigie_config(payload: VigieRuntimeConfigUpdate,
                              admin: SuperAdminProfile, db: Session = Depends(get_db)):
    if payload.enabled and payload.provider == "cloudflare_workers_ai" and not (
            os.getenv("CLOUDFLARE_ACCOUNT_ID") and os.getenv("CLOUDFLARE_API_TOKEN")):
        raise HTTPException(409, {"code": "vigie_provider_not_configured",
            "message": "Le fournisseur est choisi, mais ses identifiants serveur ne sont pas configurés."})
    row = db.scalar(select(VigieRuntimeConfig).where(
        VigieRuntimeConfig.id == 1).with_for_update())
    old_value = _vigie_runtime_public(row)
    if row is None:
        row = VigieRuntimeConfig(id=1)
        db.add(row)
    row.enabled = payload.enabled
    row.provider = payload.provider
    row.model = effective_vigie_model(payload.model)
    row.global_text_daily = payload.global_text_daily
    row.global_text_monthly = payload.global_text_monthly
    row.updated_by = admin.id
    db.add(AdminAuditLog(actor_id=admin.id, action="vigie.runtime_config.updated",
        target_id="vigie", justification=payload.justification,
        old_value=old_value,
        new_value=payload.model_dump(mode="json", exclude={"justification"})))
    db.commit()
    db.refresh(row)
    return _vigie_runtime_public(row)


@router.get("/admin/vigie/usage")
def admin_vigie_usage(admin: SuperAdminProfile, db: Session = Depends(get_db)):
    """Aggregate request counts only; no prompts or answers are retained."""
    now = datetime.now(timezone.utc)
    day_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    day_count = db.scalar(select(func.count()).select_from(VigieUsageEvent).where(
        VigieUsageEvent.created_at >= day_start)) or 0
    month_count = db.scalar(select(func.count()).select_from(VigieUsageEvent).where(
        VigieUsageEvent.created_at >= month_start)) or 0
    outcomes = {status: count for status, count in db.execute(
        select(VigieUsageEvent.status, func.count()).where(
            VigieUsageEvent.created_at >= month_start).group_by(VigieUsageEvent.status)).all()}
    return {"text_requests_today": day_count, "text_requests_this_month": month_count,
            "outcomes_this_month": outcomes, "checked_at": now}


def add_months(value: datetime, months: int) -> datetime:
    month_index = value.month - 1 + months
    year = value.year + month_index // 12
    month = month_index % 12 + 1
    day = min(value.day, calendar.monthrange(year, month)[1])
    return value.replace(year=year, month=month, day=day)


def _subscription_start(user_id: uuid.UUID, db: Session, now: datetime, workspace_id=None) -> datetime:
    scope = Subscription.workspace_id == workspace_id if workspace_id else Subscription.user_id == user_id
    previous = db.scalar(select(Subscription).where(scope,
        Subscription.status == SubscriptionStatus.active,
        Subscription.started_at <= now).order_by(Subscription.expires_at.desc()).limit(1))
    return previous.expires_at if previous and previous.expires_at > now else now


@router.post("/admin/payments/{payment_id}/approve")
def approve_subscription_payment(payment_id: uuid.UUID, payload: AdminPaymentDecision,
        admin: AdminPaymentsReview, db: Session = Depends(get_db)):
    # Workspace payment requests and approvals lock Profile -> Workspace -> Plan.
    # This common order serializes workspace quota/contract changes without a cycle.
    payment_owner = db.scalar(select(SubscriptionPayment.user_id).where(
        SubscriptionPayment.id == payment_id))
    if payment_owner is None:
        raise HTTPException(404, "Demande de paiement introuvable.")
    db.scalar(select(Profile.id).where(Profile.id == payment_owner).with_for_update())
    payment_workspace_id = db.scalar(select(SubscriptionPayment.workspace_id).where(
        SubscriptionPayment.id == payment_id))
    if payment_workspace_id is not None and db.scalar(select(Workspace.id).where(
            Workspace.id == payment_workspace_id).with_for_update()) is None:
        raise HTTPException(404, "Espace de travail introuvable.")
    payment_plan_code = db.scalar(select(SubscriptionPayment.plan_code).where(
        SubscriptionPayment.id == payment_id))
    plan_row = None
    if payment_plan_code:
        plan_row = db.scalar(select(SubscriptionPlan).where(
            SubscriptionPlan.code == payment_plan_code).with_for_update())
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
    if plan is None or (payment.plan_snapshot is None
            and not plan_is_purchasable(plan_row)):
        raise HTTPException(409, "La formule de la demande n’existe plus.")
    quoted_plan = (plan_snapshot(plan) if payment.plan_snapshot is None
                   else payment.plan_snapshot)
    from app.plans import plan_from_snapshot
    snapshot_plan = plan_from_snapshot(quoted_plan)
    period_months = snapshot_plan.period_months
    if payment.months % period_months:
        raise HTTPException(409, "La durée enregistrée ne correspond plus à la période de la formule.")
    periods = payment.months // period_months
    try:
        snapshot_total = price_for_duration(snapshot_plan, payment.months,
                                            now=payment.created_at)
    except ValueError as exc:
        raise HTTPException(409, "La durée enregistrée ne correspond plus à la période de la formule.") from exc
    # Accept the legacy undiscounted quote for pending payments created before
    # annual discounts were introduced. New amounts are always checked against
    # the frozen plan snapshot, which also handles rounded annual averages.
    legacy_total = effective_price(snapshot_plan, payment.created_at) * periods
    frozen_unit_total = (payment.unit_price * periods
                         if payment.unit_price is not None else None)
    accepted_totals = {snapshot_total, legacy_total}
    if frozen_unit_total is not None:
        accepted_totals.add(frozen_unit_total)
    if payment.amount not in accepted_totals:
        raise HTTPException(409, {"code": "payment_amount_mismatch",
            "message": "Le montant enregistré ne correspond pas au tarif convenu au moment de la demande."})
    now = datetime.now(timezone.utc)
    start = _subscription_start(payment.user_id, db, now, payment.workspace_id)
    state = (state_for_workspace(payment.workspace_id, db) if payment.workspace_id
             else state_for_user(payment.user_id, db))
    if state.status in ("active", "grace_period") and state.plan.code != payment.plan_code:
        raise HTTPException(409, {"code": "plan_change_policy_unconfigured",
            "message": "Les règles de changement de formule doivent être approuvées avant cette validation."})
    expires = add_months(start, payment.months)
    subscription = Subscription(user_id=payment.user_id, workspace_id=payment.workspace_id,
        created_by=payment.user_id, plan_code=payment.plan_code,
        status=SubscriptionStatus.active, started_at=start, expires_at=expires,
        grace_days=settings().subscription_grace_days, plan_snapshot=quoted_plan)
    db.add(subscription)
    db.flush()
    payment.subscription_id = subscription.id
    payment.status = PaymentStatus.verified
    payment.verified_by = admin.id
    db.add(AdminAuditLog(actor_id=admin.id, action="subscription.payment_approved",
        workspace_id=payment.workspace_id, target_id=str(payment.id),
        justification=payload.justification.strip()))
    db.commit()
    return {"payment_id": str(payment.id), "subscription_id": str(subscription.id),
        "status": payment.status.value, "started_at": start, "expires_at": expires}


@router.post("/admin/payments/{payment_id}/reject")
def reject_subscription_payment(payment_id: uuid.UUID, payload: AdminPaymentDecision,
        admin: AdminPaymentsReview, db: Session = Depends(get_db)):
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
        workspace_id=payment.workspace_id, target_id=str(payment.id),
        justification=payload.justification.strip()))
    db.commit()
    return {"payment_id": str(payment.id), "status": payment.status.value}


@router.post("/admin/subscriptions/activate")
def activate_subscription(payload: AdminActivation, admin: AdminSubscriptionsManage,
                          db: Session = Depends(get_db)):
    user = db.get(Profile, payload.user_id)
    if user is None:
        raise HTTPException(404, "Compte ou formule active introuvable.")
    db.scalar(select(Profile.id).where(Profile.id == user.id).with_for_update())
    workspace = (db.get(Workspace, payload.workspace_id) if payload.workspace_id
                 else ensure_personal_workspace(user.id, user.full_name or "", db))
    if workspace is None or workspace.owner_user_id != user.id:
        raise HTTPException(404, "Espace de l’entreprise introuvable pour ce propriétaire.")
    db.scalar(select(Workspace.id).where(Workspace.id == workspace.id).with_for_update())
    plan = db.scalar(select(SubscriptionPlan).where(
        SubscriptionPlan.code == payload.plan_code).with_for_update())
    if plan is None and payload.plan_code in DEFAULT_PLANS:
        from app.plans import DEFAULT_PLANS
        source = DEFAULT_PLANS[payload.plan_code]
        plan = SubscriptionPlan(code=source.code, label=source.label,
            monthly_price=source.monthly_price, max_products=source.max_products,
            max_operations_month=source.max_operations_month,
            max_open_credits=source.max_open_credits, history_days=source.history_days,
            voice_minutes=source.voice_minutes, max_members=source.max_members,
            owner_counts_toward_member_limit=source.owner_counts_toward_member_limit,
            features=source.features, active=True)
        db.add(plan)
        db.flush()
    if user is None or plan is None or not plan_is_purchasable(plan):
        raise HTTPException(404, "Compte ou formule active introuvable.")
    try:
        expected_amount = price_for_duration(effective_plan(plan.code, db), payload.months)
    except (ValueError, TypeError) as exc:
        raise HTTPException(422, "La durée ne correspond pas à la période de facturation.") from exc
    if payload.payment_amount < expected_amount:
        raise HTTPException(422, "Le paiement enregistré est inférieur au tarif de la formule.")
    if db.scalar(select(SubscriptionPayment).where(SubscriptionPayment.reference == payload.reference)):
        raise HTTPException(409, "Cette référence de paiement existe déjà.")
    now = datetime.now(timezone.utc)
    db.scalar(select(Profile.id).where(Profile.id == user.id).with_for_update())
    previous = db.scalar(select(Subscription).where(Subscription.workspace_id == workspace.id,
        Subscription.status == SubscriptionStatus.active,
        Subscription.started_at <= now).order_by(Subscription.expires_at.desc()).limit(1))
    start = previous.expires_at if previous and previous.expires_at > now else now
    expiry = add_months(start, payload.months)
    subscription = Subscription(user_id=user.id, workspace_id=workspace.id,
        created_by=admin.id, plan_code=plan.code,
        status=SubscriptionStatus.active, started_at=start, expires_at=expiry,
        grace_days=settings().subscription_grace_days,
        plan_snapshot=plan_snapshot(effective_plan(plan.code, db)))
    db.add(subscription)
    db.flush()
    payment = SubscriptionPayment(user_id=user.id, workspace_id=workspace.id,
        created_by=admin.id, subscription_id=subscription.id,
        amount=payload.payment_amount, payment_method=payload.payment_method,
        reference=payload.reference, plan_code=plan.code, months=payload.months,
        unit_price=expected_amount // (payload.months // plan.period_months),
        plan_snapshot=plan_snapshot(effective_plan(plan.code, db)),
        status=PaymentStatus.verified, verified_by=admin.id)
    db.add(payment)
    db.add(AdminAuditLog(actor_id=admin.id, workspace_id=workspace.id,
        action="subscription.activated",
        target_id=str(user.id), justification=payload.justification.strip()))
    db.commit()
    return {"subscription_id": str(subscription.id), "plan": plan.code,
            "status": subscription.status.value, "expires_at": expiry}


@router.post("/admin/users/{user_id}/reset-pin")
def reset_pin(user_id: uuid.UUID, payload: AdminActionJustification,
              admin: AdminAccountSupport, db: Session = Depends(get_db)):
    cfg = settings()
    user = db.get(Profile, user_id)
    if user is None:
        raise HTTPException(404, "Compte introuvable.")
    if user.id == admin.id:
        raise HTTPException(409, {"code": "cannot_reset_own_pin",
            "message": "Utilisez la récupération de compte plutôt que cette action d’assistance."})
    if user.role is Role.super_admin:
        raise HTTPException(403, {"code": "super_admin_recovery_owner_only",
            "message": "Seul le Super Administrateur peut rétablir l’accès d’un compte propriétaire."})
    if user.role is Role.admin and admin.role is not Role.super_admin:
        raise HTTPException(403, {"code": "administrator_recovery_owner_only",
            "message": "Seul le Super Administrateur peut rétablir l’accès d’un autre administrateur."})
    if not cfg.supabase_service_role_key:
        raise HTTPException(503, {"code": "admin_auth_unconfigured", "message": "La clé d’administration Supabase n’est pas configurée."})
    # Auth is password-based and the client requires at least 8 characters.
    # Use a one-time, easy-to-transcribe alphanumeric password that cannot be
    # confused with the app's former six-digit PIN terminology.
    alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789"
    temporary_password = "".join(secrets.choice(alphabet) for _ in range(16))
    base = cfg.supabase_url.rstrip("/")
    key = cfg.supabase_service_role_key.get_secret_value()
    try:
        response = httpx.put(f"{base}/auth/v1/admin/users/{user.id}",
            headers={"apikey": key, "Authorization": f"Bearer {key}"},
            json={"password": temporary_password}, timeout=10)
        response.raise_for_status()
    except httpx.HTTPError as exc:
        raise HTTPException(502, {"code": "auth_admin_failed", "message": "La réinitialisation Supabase a échoué."}) from exc
    user.must_change_pin = True
    db.add(AdminAuditLog(actor_id=admin.id, action="auth.pin_reset",
        target_id=str(user.id), justification=payload.justification.strip()))
    db.commit()
    # The temporary password is returned once; never persist or log it.
    return {"user_id": str(user.id), "temporary_password": temporary_password,
        "must_change_pin": True}
