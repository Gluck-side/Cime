"""Workspace discovery, creation, and server-side authorization context."""
from dataclasses import dataclass
import hashlib
import re
import secrets
import uuid
from datetime import datetime, timedelta, timezone
from typing import Annotated

from fastapi import APIRouter, Depends, Header, HTTPException, status
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import func, or_, select, update
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.auth import CurrentProfile
from app.db import get_db
from app.models import (AdminAuditLog, Profile, ProspectingActivity, Workspace, WorkspaceInvitation,
                        WorkspaceMember, WorkspaceRolePermission, WorkspaceSettings,
                        WorkspaceType)
from app.plans import (BASIC_OR_HIGHER_PLAN_CODES, MINIMUM_PLAN_FEATURES,
                       STANDARD_OR_HIGHER_PLAN_CODES, state_for_workspace)


ROLE_PERMISSIONS = {
    "admin": {"workspace.read", "workspace.members.read", "workspace.members.manage",
              "workspace.settings.manage", "products.read", "products.write",
              "sales.read", "sales.write", "purchases.read", "purchases.write",
              "stock.read", "stock.write", "expenses.read", "expenses.write", "expenses.update",
              "subscriptions.read", "subscriptions.manage"},
    "manager": {"workspace.read", "workspace.members.read", "workspace.members.manage",
                "workspace.settings.manage", "products.read", "products.write",
                "sales.read", "sales.write", "purchases.read", "purchases.write",
                "stock.read", "stock.write", "expenses.read", "expenses.write",
                "subscriptions.read"},
    "cashier": {"workspace.read", "sales.read", "sales.write", "sales.catalog.read", "stock.read"},
    "seller": {"workspace.read", "sales.read", "sales.write", "sales.catalog.read", "stock.read"},
    "stock_manager": {"workspace.read", "products.read", "products.write", "purchases.read",
                      "purchases.write", "stock.read", "stock.write", "expenses.read", "expenses.update"},
    "member": {"workspace.read", "products.read", "sales.read", "purchases.read",
               "stock.read", "expenses.read"},
    "viewer": {"workspace.read", "products.read", "sales.read", "purchases.read",
               "stock.read", "expenses.read"},
}


@dataclass(frozen=True)
class WorkspaceContext:
    id: uuid.UUID
    owner_user_id: uuid.UUID
    role: str
    is_owner: bool
    permissions: frozenset[str]

    def allows(self, permission: str) -> bool:
        return self.is_owner or permission in self.permissions


WORKSPACE_TYPE_FEATURES = {
    "association": "workspace_association",
    "delivery": "workspace_delivery",
    "restaurant": "workspace_restaurant",
    "hospitality": "workspace_hospitality",
    "import_export": "workspace_import_export",
}


class WorkspaceCreate(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    workspace_type: str = Field(
        default="business",
        pattern="^(business|family|association|agriculture|livestock|restaurant|hospitality|import_export|delivery)$",
    )


class InvitationCreate(BaseModel):
    email: str | None = Field(default=None, max_length=320)
    phone_number: str | None = Field(default=None, pattern=r"^\+[1-9][0-9]{7,14}$")
    role: str = Field(pattern="^(admin|manager|cashier|seller|stock_manager|member|viewer)$")
    expires_in_hours: int = Field(default=168, ge=1, le=720)

    @model_validator(mode="after")
    def validate_target(self):
        if (self.email is None) == (self.phone_number is None):
            raise ValueError("Indiquez exactement une adresse e-mail ou un numéro de téléphone.")
        if self.email is not None:
            value = self.email.strip().lower()
            if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", value):
                raise ValueError("Saisissez une adresse e-mail valide.")
            self.email = value
        return self


class InvitationToken(BaseModel):
    token: str = Field(min_length=32, max_length=128)


class MemberRoleUpdate(BaseModel):
    role: str = Field(pattern="^(admin|manager|cashier|seller|stock_manager|member|viewer)$")


router = APIRouter(prefix="/api/v1/workspaces", tags=["espaces de travail"])


def _seed_workspace_catalog(db: Session) -> None:
    types = (("personal", "Personnel"), ("family", "Famille"),
             ("business", "Entreprise"), ("association", "Association / tontine"),
             ("agriculture", "Agriculture"),
             ("livestock", "Élevage"), ("restaurant", "Restauration"),
             ("hospitality", "Hôtellerie"), ("import_export", "Import-export"),
             ("delivery", "Livraison"), ("prospecting", "Prospection CIME"))
    for code, label in types:
        if db.get(WorkspaceType, code) is None:
            db.add(WorkspaceType(code=code, label=label, enabled=True))
    if db.scalar(select(WorkspaceRolePermission.role).limit(1)) is None:
        for role, permissions in ROLE_PERMISSIONS.items():
            all_keys = {key for values in ROLE_PERMISSIONS.values() for key in values}
            db.add_all(WorkspaceRolePermission(role=role, permission_key=key,
                                               allowed=key in permissions) for key in all_keys)
    db.flush()


def ensure_personal_workspace(profile_id: uuid.UUID, name: str, db: Session) -> Workspace:
    # Serialize first-time workspace creation; the partial unique index remains
    # the final guard if concurrent transactions race despite row locking.
    db.scalar(select(Profile.id).where(Profile.id == profile_id).with_for_update())
    workspace = db.scalar(select(Workspace).where(
        Workspace.owner_user_id == profile_id, Workspace.workspace_type == "personal"))
    if workspace is not None:
        return workspace
    _seed_workspace_catalog(db)
    workspace = Workspace(workspace_type="personal", name=name.strip() or "Espace personnel",
                          owner_user_id=profile_id, created_by=profile_id)
    db.add(workspace)
    db.flush()
    now = datetime.now(timezone.utc)
    db.add(WorkspaceMember(workspace_id=workspace.id, user_id=profile_id,
                           role="admin", status="active", invited_by=profile_id,
                           joined_at=now))
    db.add(WorkspaceSettings(workspace_id=workspace.id))
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        workspace = db.scalar(select(Workspace).where(
            Workspace.owner_user_id == profile_id, Workspace.workspace_type == "personal"))
        if workspace is None:
            raise
        return workspace
    db.refresh(workspace)
    return workspace


def resolve_workspace(profile: CurrentProfile, db: Session = Depends(get_db),
                      workspace_id: Annotated[str | None, Header(alias="X-Workspace-ID")] = None
                      ) -> WorkspaceContext:
    if workspace_id is None:
        workspace = ensure_personal_workspace(profile.id, profile.full_name or "", db)
    else:
        try:
            requested_id = uuid.UUID(workspace_id)
        except ValueError as exc:
            raise HTTPException(404, "Espace introuvable.") from exc
        workspace = db.get(Workspace, requested_id)
        if workspace is None:
            raise HTTPException(404, "Espace introuvable.")
        if workspace.owner_user_id == profile.id:
            return WorkspaceContext(workspace.id, workspace.owner_user_id, "owner", True,
                                    frozenset(ROLE_PERMISSIONS["admin"]))
    if workspace.owner_user_id == profile.id:
        return WorkspaceContext(workspace.id, workspace.owner_user_id, "owner", True,
                                frozenset(ROLE_PERMISSIONS["admin"]))
    membership = db.scalar(select(WorkspaceMember).where(
        WorkspaceMember.workspace_id == workspace.id,
        WorkspaceMember.user_id == profile.id,
        WorkspaceMember.status == "active"))
    if membership is None:
        raise HTTPException(404, "Espace introuvable.")
    permissions = _member_permissions(workspace, membership.role, db)
    return WorkspaceContext(workspace.id, workspace.owner_user_id, membership.role,
                            False, permissions)


ActiveWorkspace = Annotated[WorkspaceContext, Depends(resolve_workspace)]


def _member_permissions(workspace: Workspace, role: str, db: Session) -> frozenset[str]:
    if workspace.workspace_type == "prospecting":
        activity = db.scalar(select(ProspectingActivity).where(
            ProspectingActivity.workspace_id == workspace.id))
        configured = activity.role_permissions if activity else {}
        role_permissions = set(configured.get(role, [])) if isinstance(configured, dict) else set()
        mapping = {"activity.read": "workspace.read",
                   "team.read": "workspace.members.read",
                   "team.manage": "workspace.members.manage",
                   "settings.manage": "workspace.settings.manage"}
        return frozenset(mapping[key] for key in role_permissions if key in mapping)
    permissions = frozenset(db.scalars(select(WorkspaceRolePermission.permission_key).where(
        WorkspaceRolePermission.role == role,
        WorkspaceRolePermission.allowed.is_(True))).all())
    if role == "admin":
        permissions |= frozenset({"expenses.update"})
    elif role == "stock_manager":
        permissions |= frozenset({"expenses.read", "expenses.update"})
    return permissions


def require_workspace_permission(context: WorkspaceContext, permission: str) -> None:
    if not context.allows(permission):
        raise HTTPException(403, {"code": "workspace_permission_denied",
                                  "permission": permission})


def _fresh_write_context(workspace_id: uuid.UUID, profile: Profile, db: Session,
                         permission: str) -> WorkspaceContext:
    """Lock workspace and current membership before a sensitive write."""
    workspace = db.scalar(select(Workspace).where(Workspace.id == workspace_id).with_for_update())
    if workspace is None:
        raise HTTPException(404, "Espace introuvable.")
    if workspace.owner_user_id == profile.id:
        context = WorkspaceContext(workspace.id, workspace.owner_user_id, "owner", True,
                                   frozenset(ROLE_PERMISSIONS["admin"]))
    else:
        member = db.scalar(select(WorkspaceMember).where(
            WorkspaceMember.workspace_id == workspace.id,
            WorkspaceMember.user_id == profile.id,
            WorkspaceMember.status == "active").with_for_update())
        if member is None:
            raise HTTPException(404, "Espace introuvable.")
        permissions = _member_permissions(workspace, member.role, db)
        context = WorkspaceContext(workspace.id, workspace.owner_user_id, member.role,
                                   False, permissions)
    require_workspace_permission(context, permission)
    return context


def _hash_invitation_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def _normalize_phone(value: str | None) -> str | None:
    if not value:
        return None
    return re.sub(r"[\s().-]", "", value)


def _expire_pending_invitations(workspace_id: uuid.UUID, db: Session,
                                now: datetime) -> None:
    db.execute(update(WorkspaceInvitation).where(
        WorkspaceInvitation.workspace_id == workspace_id,
        WorkspaceInvitation.status == "pending",
        WorkspaceInvitation.expires_at <= now
    ).values(status="expired").execution_options(synchronize_session=False))


def _seat_usage(workspace_id: uuid.UUID, db: Session, now: datetime) -> tuple[int | None, int]:
    """Return configured seats and active/reserved member count."""
    _expire_pending_invitations(workspace_id, db, now)
    workspace = db.get(Workspace, workspace_id)
    if workspace is None:
        raise HTTPException(404, "Espace introuvable.")
    if workspace.workspace_type == "prospecting":
        limit, owner_counts = None, False
    else:
        state = state_for_workspace(workspace_id, db)
        limit = state.plan.max_members
        owner_counts = state.plan.owner_counts_toward_member_limit
        if limit is None or owner_counts is None:
            limit = None
    members_query = select(func.count()).select_from(WorkspaceMember).where(
        WorkspaceMember.workspace_id == workspace_id,
        WorkspaceMember.status == "active")
    if not owner_counts:
        workspace = db.get(Workspace, workspace_id)
        members_query = members_query.where(WorkspaceMember.user_id != workspace.owner_user_id)
    active = db.scalar(members_query) or 0
    pending = db.scalar(select(func.count()).select_from(WorkspaceInvitation).where(
        WorkspaceInvitation.workspace_id == workspace_id,
        WorkspaceInvitation.status == "pending",
        WorkspaceInvitation.expires_at > now)) or 0
    return limit, active + pending


def _require_invitation_capacity(workspace_id: uuid.UUID, db: Session,
                                 now: datetime, *, already_reserved: bool = False) -> tuple[int | None, int]:
    limit, used = _seat_usage(workspace_id, db, now)
    if limit is None:
        workspace = db.get(Workspace, workspace_id)
        if workspace and workspace.workspace_type == "prospecting":
            return None, used
        raise HTTPException(409, {"code": "member_limit_unconfigured",
            "message": "Le quota de membres de cette formule n’est pas défini. Aucune nouvelle invitation ne peut être activée."})
    effective_used = max(0, used - (1 if already_reserved else 0))
    if effective_used >= limit:
        raise HTTPException(409, {"code": "member_limit_reached",
            "message": "Le quota de membres de l’espace est atteint. Aucun membre existant n’a été retiré.",
            "limit": limit, "used": used, "upgrade_available": True})
    return limit, used


def _write_audit(db: Session, context: WorkspaceContext, actor_id: uuid.UUID,
                 action: str, target_id: str, old_value: dict | None = None,
                 new_value: dict | None = None) -> None:
    db.add(AdminAuditLog(workspace_id=context.id, actor_id=actor_id,
        action=action, target_id=target_id,
        justification="Action de gestion de l’espace effectuée par son membre autorisé.",
        old_value=old_value, new_value=new_value))


def _check_assignable_role(context: WorkspaceContext, role: str, *,
                           prospecting_activity: bool = False) -> None:
    if prospecting_activity and role not in {"admin", "manager", "seller", "member"}:
        raise HTTPException(422, "Choisissez l’un des quatre rôles de l’activité de prospection.")
    if role not in ROLE_PERMISSIONS or role == "owner":
        raise HTTPException(422, "Rôle d’espace inconnu.")
    if context.is_owner:
        return
    if prospecting_activity:
        # Activity administrators can assign any of the four prospecting roles.
        # A delegated team manager can manage the team without promoting anyone
        # to activity administrator.
        if context.role == "admin":
            return
        if role == "admin":
            raise HTTPException(403, {"code": "workspace_role_assignment_denied",
                "message": "Seul le Super Administrateur ou l’Administrateur de l’activité peut attribuer ce rôle."})
        return
    if context.role == "admin" and role not in {"cashier", "seller", "stock_manager", "member", "viewer"}:
        raise HTTPException(403, {"code": "workspace_role_assignment_denied",
                                  "message": "Seul le propriétaire peut attribuer le rôle administrateur."})
    if context.role == "manager" and role not in {"cashier", "seller", "stock_manager", "member", "viewer"}:
        raise HTTPException(403, {"code": "workspace_role_assignment_denied",
                                  "message": "Un gestionnaire peut uniquement affecter les rôles opérationnels."})


def _verify_target_manager(context: WorkspaceContext, actor: Profile,
                           target: WorkspaceMember, *,
                           prospecting_activity: bool = False) -> None:
    if target.user_id == context.owner_user_id:
        raise HTTPException(409, {"code": "workspace_owner_protected",
                                  "message": "Le propriétaire ne peut pas être retiré par cette opération."})
    if context.is_owner:
        return
    if prospecting_activity:
        if context.role == "admin":
            return
        if target.role == "admin":
            raise HTTPException(403, {"code": "workspace_member_management_denied",
                "message": "Seul le Super Administrateur ou l’Administrateur de l’activité peut modifier ce membre."})
        return
    if context.role == "manager" and target.role in {"admin", "manager"}:
        raise HTTPException(403, {"code": "workspace_member_management_denied",
                                  "message": "Un gestionnaire ne peut pas modifier un administrateur ou un autre gestionnaire."})
    if context.role == "admin" and target.role == "admin":
        raise HTTPException(403, {"code": "workspace_member_management_denied",
                                  "message": "Seul le propriétaire peut modifier un administrateur."})


@router.get("")
def list_workspaces(profile: CurrentProfile, db: Session = Depends(get_db)):
    ensure_personal_workspace(profile.id, profile.full_name or "", db)
    member_ids = select(WorkspaceMember.workspace_id).where(
        WorkspaceMember.user_id == profile.id, WorkspaceMember.status == "active")
    rows = db.scalars(select(Workspace).where(
        Workspace.workspace_type != "prospecting",
        or_(Workspace.owner_user_id == profile.id, Workspace.id.in_(member_ids))
    ).order_by(Workspace.created_at)).all()
    result = []
    for row in rows:
        owner = row.owner_user_id == profile.id
        membership = None if owner else db.scalar(select(WorkspaceMember).where(
            WorkspaceMember.workspace_id == row.id, WorkspaceMember.user_id == profile.id,
            WorkspaceMember.status == "active"))
        role = "owner" if owner else membership.role
        permissions = (set(ROLE_PERMISSIONS["admin"]) if owner else set(
            db.scalars(select(WorkspaceRolePermission.permission_key).where(
                WorkspaceRolePermission.role == role, WorkspaceRolePermission.allowed.is_(True))).all()))
        if role == "admin":
            permissions.add("expenses.update")
        elif role == "stock_manager":
            permissions.update({"expenses.read", "expenses.update"})
        permissions = sorted(permissions)
        result.append({"id": str(row.id), "name": row.name, "type": row.workspace_type,
                       "owner": owner, "role": role, "permissions": permissions})
    return result


@router.post("", status_code=201)
def create_workspace(payload: WorkspaceCreate, profile: CurrentProfile,
                     db: Session = Depends(get_db)):
    _seed_workspace_catalog(db)
    owned_ids = db.scalars(select(Workspace.id).where(
        Workspace.owner_user_id == profile.id)).all()
    if not owned_ids:
        personal = ensure_personal_workspace(profile.id, profile.full_name or "", db)
        owned_ids = [personal.id]
    owned_states = [state_for_workspace(workspace_id, db) for workspace_id in owned_ids]
    if not any(state.plan.features.get("multi_workspace", False) for state in owned_states):
        raise HTTPException(403, {"code": "plan_required",
            "feature": "multi_workspace",
            "message": "La création d’espaces supplémentaires est disponible à partir de la formule Basique."})
    required_feature = WORKSPACE_TYPE_FEATURES.get(payload.workspace_type)
    if required_feature:
        minimum_plan = MINIMUM_PLAN_FEATURES.get(required_feature, "standard")
        allowed_plans = (BASIC_OR_HIGHER_PLAN_CODES if minimum_plan == "basic"
                         else STANDARD_OR_HIGHER_PLAN_CODES)
        entitled = any(state.plan.code in allowed_plans
                       and state.plan.features.get(required_feature, False)
                       for state in owned_states)
    else:
        entitled = True
    if required_feature and not entitled:
        raise HTTPException(403, {"code": "plan_required", "feature": required_feature,
            "minimum_plan": minimum_plan,
            "message": ("Cet espace nécessite la formule Basique ou supérieure."
                if minimum_plan == "basic" else
                "Cette catégorie d’espace nécessite une formule qui active ce droit, disponible à partir de Standard.")})
    workspace = Workspace(workspace_type=payload.workspace_type, name=payload.name.strip(),
                          owner_user_id=profile.id, created_by=profile.id)
    db.add(workspace)
    db.flush()
    now = datetime.now(timezone.utc)
    db.add(WorkspaceMember(workspace_id=workspace.id, user_id=profile.id,
                           role="admin", status="active", invited_by=profile.id,
                           joined_at=now))
    db.add(WorkspaceSettings(workspace_id=workspace.id))
    db.commit()
    return {"id": str(workspace.id), "name": workspace.name,
            "type": workspace.workspace_type, "owner": True}


@router.get("/{workspace_id}/members")
def list_workspace_members(workspace_id: uuid.UUID, profile: CurrentProfile,
                           db: Session = Depends(get_db)):
    context = resolve_workspace(profile, db, str(workspace_id))
    require_workspace_permission(context, "workspace.members.read")
    rows = db.scalars(select(WorkspaceMember).where(
        WorkspaceMember.workspace_id == context.id,
        WorkspaceMember.status.in_(("active", "invited", "suspended")))).all()
    users = {item.id: item for item in db.scalars(select(Profile).where(
        Profile.id.in_([row.user_id for row in rows]))).all()} if rows else {}
    member_emails = {}
    if rows:
        accepted_invites = db.scalars(select(WorkspaceInvitation).where(
            WorkspaceInvitation.workspace_id == context.id,
            WorkspaceInvitation.status == "accepted",
            WorkspaceInvitation.accepted_by.in_([row.user_id for row in rows]),
            WorkspaceInvitation.email.is_not(None),
        ).order_by(WorkspaceInvitation.created_at.desc())).all()
        for invite in accepted_invites:
            member_emails.setdefault(invite.accepted_by, invite.email)
    return [{"id": str(row.id), "user_id": str(row.user_id), "role": row.role,
             "status": row.status, "joined_at": row.joined_at,
             "full_name": users[row.user_id].full_name,
             "phone_number": users[row.user_id].phone_number,
             "email": member_emails.get(row.user_id),
             "is_owner": row.user_id == context.owner_user_id} for row in rows]


@router.get("/{workspace_id}/seats")
def workspace_seats(workspace_id: uuid.UUID, profile: CurrentProfile,
                     db: Session = Depends(get_db)):
    context = resolve_workspace(profile, db, str(workspace_id))
    require_workspace_permission(context, "workspace.members.read")
    now = datetime.now(timezone.utc)
    limit, used = _seat_usage(context.id, db, now)
    state = state_for_workspace(context.id, db)
    db.commit()
    return {"workspace_id": str(context.id), "limit": limit, "used": used,
            "remaining": None if limit is None else max(0, limit - used),
            "status": "unconfigured" if limit is None else
                "limit_reached" if used >= limit else "available",
            "owner_included": state.plan.owner_counts_toward_member_limit}


@router.get("/{workspace_id}/invitations")
def list_workspace_invitations(workspace_id: uuid.UUID, profile: CurrentProfile,
                               db: Session = Depends(get_db)):
    context = resolve_workspace(profile, db, str(workspace_id))
    require_workspace_permission(context, "workspace.members.manage")
    now = datetime.now(timezone.utc)
    _expire_pending_invitations(context.id, db, now)
    rows = db.scalars(select(WorkspaceInvitation).where(
        WorkspaceInvitation.workspace_id == context.id).order_by(
            WorkspaceInvitation.created_at.desc())).all()
    db.commit()
    return [{"id": str(row.id), "phone_number": row.phone_number, "email": row.email,
             "role": row.role, "status": row.status, "expires_at": row.expires_at,
             "created_at": row.created_at} for row in rows]


@router.post("/{workspace_id}/invitations", status_code=status.HTTP_201_CREATED)
def create_workspace_invitation(workspace_id: uuid.UUID, payload: InvitationCreate,
                                profile: CurrentProfile, db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace_id, profile, db, "workspace.members.manage")
    workspace = db.get(Workspace, context.id)
    _check_assignable_role(context, payload.role,
        prospecting_activity=bool(workspace and workspace.workspace_type == "prospecting"))
    now = datetime.now(timezone.utc)
    email = payload.email
    phone = _normalize_phone(payload.phone_number)
    target_key = email if email else phone
    existing_user = None
    if phone:
        existing_user = db.scalar(select(Profile).where(Profile.phone_number == phone))
    if existing_user is not None:
        existing_member = db.scalar(select(WorkspaceMember).where(
            WorkspaceMember.workspace_id == context.id,
            WorkspaceMember.user_id == existing_user.id,
            WorkspaceMember.status == "active"))
        if existing_member is not None:
            raise HTTPException(409, {"code": "already_workspace_member",
                                      "message": "Ce compte est déjà membre de cet espace."})
        blocked_member = db.scalar(select(WorkspaceMember).where(
            WorkspaceMember.workspace_id == context.id,
            WorkspaceMember.user_id == existing_user.id,
            WorkspaceMember.status == "suspended"))
        if blocked_member is not None:
            raise HTTPException(409, {"code": "workspace_member_suspended",
                                      "message": "Ce membre est suspendu. Réactivez ou révoquez son adhésion avant de l’inviter."})
    elif email:
        previous_email_invite = db.scalar(select(WorkspaceInvitation).where(
            WorkspaceInvitation.workspace_id == context.id,
            WorkspaceInvitation.email == email,
            WorkspaceInvitation.status == "accepted",
        ).order_by(WorkspaceInvitation.created_at.desc()))
        if previous_email_invite and previous_email_invite.accepted_by:
            existing_member = db.scalar(select(WorkspaceMember).where(
                WorkspaceMember.workspace_id == context.id,
                WorkspaceMember.user_id == previous_email_invite.accepted_by,
                WorkspaceMember.status.in_(("active", "suspended"))))
            if existing_member is not None:
                code = "workspace_member_suspended" if existing_member.status == "suspended" else "already_workspace_member"
                message = ("Ce membre est suspendu. Réactivez ou révoquez son adhésion avant de l’inviter."
                           if existing_member.status == "suspended" else
                           "Ce compte est déjà membre de cet espace.")
                raise HTTPException(409, {"code": code, "message": message})
    _require_invitation_capacity(context.id, db, now)
    duplicate = db.scalar(select(WorkspaceInvitation.id).where(
        WorkspaceInvitation.workspace_id == context.id,
        WorkspaceInvitation.target_key == target_key,
        WorkspaceInvitation.status == "pending",
        WorkspaceInvitation.expires_at > now))
    if duplicate is not None:
        raise HTTPException(409, {"code": "workspace_invitation_pending",
                                  "message": "Une invitation non expirée existe déjà pour cette adresse ou ce numéro."})
    # Reuse a removed membership row; never delete the profile or its personal space.
    token = secrets.token_urlsafe(32)
    invitation = WorkspaceInvitation(workspace_id=context.id, invited_by=profile.id,
        email=email, phone_number=phone, target_key=target_key, role=payload.role,
        token_hash=_hash_invitation_token(token), status="pending",
        expires_at=now + timedelta(hours=payload.expires_in_hours))
    db.add(invitation)
    try:
        db.flush()
    except IntegrityError as exc:
        constraint_name = getattr(getattr(exc.orig, "diag", None), "constraint_name", None)
        sqlite_unique_target = (
            "UNIQUE constraint failed: workspace_invitations.workspace_id, "
            "workspace_invitations.target_key" in str(exc.orig)
        )
        db.rollback()
        if constraint_name == "uq_workspace_invitation_pending_target" or sqlite_unique_target:
            raise HTTPException(409, {"code": "workspace_invitation_pending",
                "message": "Une invitation non expirée existe déjà pour cette adresse ou ce numéro."}) from exc
        raise
    _write_audit(db, context, profile.id, "workspace.invitation.created", str(invitation.id),
        new_value={"email": email, "phone_number": phone, "role": payload.role,
                   "expires_at": invitation.expires_at.isoformat()})
    db.commit()
    return {"id": str(invitation.id), "email": email, "phone_number": phone, "role": payload.role,
            "status": invitation.status, "expires_at": invitation.expires_at,
            "token": token, "delivery": "manual_copy_required"}


@router.post("/{workspace_id}/invitations/{invitation_id}/renew")
def renew_workspace_invitation(workspace_id: uuid.UUID, invitation_id: uuid.UUID,
                              profile: CurrentProfile, db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace_id, profile, db, "workspace.members.manage")
    invitation = db.scalar(select(WorkspaceInvitation).where(
        WorkspaceInvitation.id == invitation_id,
        WorkspaceInvitation.workspace_id == context.id).with_for_update())
    if invitation is None:
        raise HTTPException(404, "Invitation introuvable.")
    now = datetime.now(timezone.utc)
    expires = invitation.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    if invitation.status not in {"pending", "expired"}:
        raise HTTPException(409, {"code": "workspace_invitation_not_renewable",
                                  "message": "Seule une invitation en attente ou expirée peut être renouvelée."})
    if expires <= now:
        invitation.status = "expired"
    _require_invitation_capacity(context.id, db, now,
                                 already_reserved=invitation.status == "pending")
    token = secrets.token_urlsafe(32)
    invitation.token_hash = _hash_invitation_token(token)
    invitation.status = "pending"
    invitation.expires_at = now + timedelta(days=7)
    _write_audit(db, context, profile.id, "workspace.invitation.renewed", str(invitation.id),
        old_value={"status": "expired" if expires <= now else "pending"},
        new_value={"status": "pending", "expires_at": invitation.expires_at.isoformat()})
    db.commit()
    return {"id": str(invitation.id), "email": invitation.email,
            "phone_number": invitation.phone_number,
            "role": invitation.role, "status": invitation.status,
            "expires_at": invitation.expires_at, "token": token,
            "delivery": "manual_copy_required"}


@router.delete("/{workspace_id}/invitations/{invitation_id}", status_code=204)
def revoke_workspace_invitation(workspace_id: uuid.UUID, invitation_id: uuid.UUID,
                                profile: CurrentProfile, db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace_id, profile, db, "workspace.members.manage")
    invitation = db.scalar(select(WorkspaceInvitation).where(
        WorkspaceInvitation.id == invitation_id,
        WorkspaceInvitation.workspace_id == context.id).with_for_update())
    if invitation is None:
        raise HTTPException(404, "Invitation introuvable.")
    if invitation.status != "pending":
        raise HTTPException(409, {"code": "workspace_invitation_not_pending",
                                  "message": "Seule une invitation en attente peut être révoquée."})
    invitation.status = "revoked"
    _write_audit(db, context, profile.id, "workspace.invitation.revoked",
                 str(invitation.id), old_value={"status": "pending"},
                 new_value={"status": "revoked"})
    db.commit()


@router.post("/invitations/accept")
def accept_workspace_invitation(payload: InvitationToken, profile: CurrentProfile,
                                db: Session = Depends(get_db)):
    return _respond_to_workspace_invitation(payload.token, profile, db, accept=True)


@router.post("/invitations/reject")
def reject_workspace_invitation(payload: InvitationToken, profile: CurrentProfile,
                                db: Session = Depends(get_db)):
    return _respond_to_workspace_invitation(payload.token, profile, db, accept=False)


def _respond_to_workspace_invitation(token: str, profile: Profile, db: Session,
                                     *, accept: bool) -> dict:
    digest = _hash_invitation_token(token)
    candidate = db.scalar(select(WorkspaceInvitation).where(
        WorkspaceInvitation.token_hash == digest))
    if candidate is None:
        raise HTTPException(404, "Invitation invalide ou déjà traitée.")
    workspace = db.scalar(select(Workspace).where(
        Workspace.id == candidate.workspace_id).with_for_update())
    if workspace is None:
        raise HTTPException(404, "Invitation invalide ou déjà traitée.")
    invitation = db.scalar(select(WorkspaceInvitation).where(
        WorkspaceInvitation.id == candidate.id).with_for_update())
    if invitation is None or invitation.status != "pending" or invitation.token_hash != digest:
        raise HTTPException(409, {"code": "workspace_invitation_not_pending",
                                  "message": "Cette invitation n’est plus en attente."})
    if invitation.email:
        current_email = (getattr(profile, "auth_email", None) or "").strip().lower()
        identity_matches = current_email == invitation.email.strip().lower()
        identity_message = "Connectez-vous avec l’adresse e-mail visée par cette invitation."
    else:
        identity_matches = _normalize_phone(invitation.phone_number) == _normalize_phone(profile.phone_number)
        identity_message = "Connectez-vous avec le numéro visé par cette invitation."
    if not identity_matches:
        raise HTTPException(403, {"code": "workspace_invitation_identity_mismatch",
                                  "message": identity_message})
    now = datetime.now(timezone.utc)
    expires = invitation.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    if expires <= now:
        invitation.status = "expired"
        db.commit()
        raise HTTPException(410, {"code": "workspace_invitation_expired",
                                  "message": "Cette invitation a expiré."})
    context = WorkspaceContext(workspace.id, workspace.owner_user_id,
        "owner", True, frozenset(ROLE_PERMISSIONS["admin"]))
    if accept:
        _require_invitation_capacity(workspace.id, db, now, already_reserved=True)
        member = db.scalar(select(WorkspaceMember).where(
            WorkspaceMember.workspace_id == workspace.id,
            WorkspaceMember.user_id == profile.id).with_for_update())
        if member is None:
            member = WorkspaceMember(workspace_id=workspace.id, user_id=profile.id,
                role=invitation.role, status="active", invited_by=invitation.invited_by,
                joined_at=now)
            db.add(member)
        elif member.status == "removed":
            member.role = invitation.role
            member.status = "active"
            member.invited_by = invitation.invited_by
            member.joined_at = now
        elif member.status == "invited":
            member.role = invitation.role
            member.status = "active"
            member.joined_at = now
        else:
            raise HTTPException(409, {"code": "workspace_membership_exists",
                                      "message": "Une adhésion existe déjà et ne peut pas être remplacée par cette invitation."})
        invitation.status = "accepted"
        invitation.accepted_by = profile.id
        _write_audit(db, context, profile.id, "workspace.invitation.accepted",
                     str(invitation.id), new_value={"user_id": str(profile.id),
                     "role": invitation.role})
    else:
        invitation.status = "rejected"
        _write_audit(db, context, profile.id, "workspace.invitation.rejected",
                     str(invitation.id), new_value={"status": "rejected"})
    db.commit()
    return {"workspace_id": str(workspace.id), "status": invitation.status,
            "role": invitation.role}


@router.patch("/{workspace_id}/members/{member_id}")
def update_workspace_member_role(workspace_id: uuid.UUID, member_id: uuid.UUID,
                                 payload: MemberRoleUpdate, profile: CurrentProfile,
                                 db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace_id, profile, db, "workspace.members.manage")
    workspace = db.get(Workspace, context.id)
    prospecting_activity = bool(workspace and workspace.workspace_type == "prospecting")
    _check_assignable_role(context, payload.role, prospecting_activity=prospecting_activity)
    member = db.scalar(select(WorkspaceMember).where(
        WorkspaceMember.id == member_id,
        WorkspaceMember.workspace_id == context.id).with_for_update())
    if member is None or member.status != "active":
        raise HTTPException(404, "Membre actif introuvable.")
    _verify_target_manager(context, profile, member, prospecting_activity=prospecting_activity)
    old_role = member.role
    member.role = payload.role
    _write_audit(db, context, profile.id, "workspace.member.role_changed",
                 str(member.id), old_value={"role": old_role},
                 new_value={"role": payload.role})
    db.commit()
    return {"id": str(member.id), "user_id": str(member.user_id),
            "role": member.role, "status": member.status}


@router.delete("/{workspace_id}/members/{member_id}", status_code=204)
def revoke_workspace_member(workspace_id: uuid.UUID, member_id: uuid.UUID,
                            profile: CurrentProfile, db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace_id, profile, db, "workspace.members.manage")
    workspace = db.get(Workspace, context.id)
    prospecting_activity = bool(workspace and workspace.workspace_type == "prospecting")
    member = db.scalar(select(WorkspaceMember).where(
        WorkspaceMember.id == member_id,
        WorkspaceMember.workspace_id == context.id).with_for_update())
    if member is None or member.status not in {"active", "suspended"}:
        raise HTTPException(404, "Membre actif introuvable.")
    _verify_target_manager(context, profile, member, prospecting_activity=prospecting_activity)
    old_status = member.status
    member.status = "removed"
    _write_audit(db, context, profile.id, "workspace.member.revoked",
                 str(member.id), old_value={"status": old_status, "role": member.role},
                 new_value={"status": "removed"})
    db.commit()


@router.delete("/{workspace_id}/membership", status_code=204)
def leave_workspace(workspace_id: uuid.UUID, profile: CurrentProfile,
                    db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace_id, profile, db, "workspace.read")
    if context.is_owner:
        raise HTTPException(409, {"code": "workspace_owner_cannot_leave",
            "message": "Transférez la propriété avant de quitter cet espace."})
    member = db.scalar(select(WorkspaceMember).where(
        WorkspaceMember.workspace_id == context.id,
        WorkspaceMember.user_id == profile.id,
        WorkspaceMember.status == "active").with_for_update())
    if member is None:
        raise HTTPException(404, "Adhésion active introuvable.")
    member.status = "removed"
    _write_audit(db, context, profile.id, "workspace.member.left", str(member.id),
                 old_value={"status": "active", "role": member.role},
                 new_value={"status": "removed"})
    db.commit()
