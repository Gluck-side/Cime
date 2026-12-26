"""Activity-scoped prospecting CRM endpoints using CIME identity and workspace membership."""
import re
import uuid
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from pydantic import BaseModel, Field
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.db import get_db
from app.models import ProspectingActivity, ProspectingLead, Workspace, WorkspaceMember
from app.workspace_routes import WorkspaceContext, _fresh_write_context, resolve_workspace


router = APIRouter(prefix="/api/v1/prospecting", tags=["prospection CIME"])

ROLE_LABELS_DEFAULT = {
    "admin": "Administrateur de l’activité",
    "manager": "Responsable commercial",
    "seller": "Agent commercial",
    "member": "Assistant administratif",
}
ROLE_PERMISSIONS_DEFAULT = {
    "admin": ["activity.read", "leads.read_all", "leads.create", "leads.update_all",
              "leads.assign", "leads.delete", "reports.read", "settings.manage", "team.read", "team.manage"],
    "manager": ["activity.read", "leads.read_all", "leads.create", "leads.update_all",
                "leads.assign", "reports.read", "team.read"],
    "seller": ["activity.read", "leads.read_assigned", "leads.create",
               "leads.update_assigned", "reports.read_assigned"],
    "member": ["activity.read", "leads.read_assigned", "leads.update_assigned"],
}
ACTIVITY_PERMISSIONS = {permission for values in ROLE_PERMISSIONS_DEFAULT.values() for permission in values}
ACTIVITY_PERMISSIONS.update({"team.read", "team.manage"})
CONTACT_STATUSES = {"unknown", "granted", "opted_out"}
PIPELINE_STATUSES = {"new", "to_qualify", "qualified", "appointment", "installed", "customer", "not_interested"}


class ProspectingLeadCreate(BaseModel):
    activity_id: uuid.UUID
    name: str = Field(min_length=1, max_length=160)
    phone: str = Field(min_length=8, max_length=24)
    business_type: str | None = Field(default=None, max_length=100)
    city: str | None = Field(default=None, max_length=100)
    source: str | None = Field(default=None, max_length=300)
    source_url: str | None = Field(default=None, max_length=1000)
    contact_status: str = "unknown"
    contact_evidence: str | None = Field(default=None, max_length=2000)
    assigned_to: uuid.UUID | None = None
    notes: str | None = Field(default=None, max_length=4000)


class ProspectingLeadPatch(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=160)
    phone: str | None = Field(default=None, min_length=8, max_length=24)
    business_type: str | None = Field(default=None, max_length=100)
    city: str | None = Field(default=None, max_length=100)
    source: str | None = Field(default=None, max_length=300)
    source_url: str | None = Field(default=None, max_length=1000)
    contact_status: str | None = None
    contact_evidence: str | None = Field(default=None, max_length=2000)
    pipeline_status: str | None = None
    assigned_to: uuid.UUID | None = None
    notes: str | None = Field(default=None, max_length=4000)


def _phone(value: str) -> str:
    cleaned = re.sub(r"[^0-9+]", "", value or "")
    if cleaned.startswith("00"):
        cleaned = "+" + cleaned[2:]
    digits = cleaned[1:] if cleaned.startswith("+") else cleaned
    if len(digits) == 8:
        return "+226" + digits
    if len(digits) == 11 and digits.startswith("226"):
        return "+" + digits
    raise HTTPException(422, "Saisissez un numéro burkinabè de 8 chiffres ou un numéro +226.")


def _activity_context(activity_id: uuid.UUID, profile, db: Session) -> tuple[ProspectingActivity, WorkspaceContext]:
    activity = db.get(ProspectingActivity, activity_id)
    if activity is None:
        raise HTTPException(404, "Activité de prospection introuvable.")
    workspace = db.get(Workspace, activity.workspace_id)
    if workspace is None or workspace.workspace_type != "prospecting":
        raise HTTPException(404, "Activité de prospection introuvable.")
    context = resolve_workspace(profile, db, str(activity.workspace_id))
    return activity, context


def _permissions(activity: ProspectingActivity, context: WorkspaceContext) -> set[str]:
    if context.is_owner:
        return set(ACTIVITY_PERMISSIONS)
    configured = activity.role_permissions or ROLE_PERMISSIONS_DEFAULT
    return set(configured.get(context.role, []))


def _require(activity: ProspectingActivity, context: WorkspaceContext, permission: str) -> None:
    if permission not in _permissions(activity, context):
        raise HTTPException(403, {"code": "prospecting_permission_denied", "permission": permission})


def _lead_data(lead: ProspectingLead) -> dict:
    return {
        "id": str(lead.id), "activity_id": str(lead.activity_id),
        "created_by": str(lead.created_by),
        "assigned_to": str(lead.assigned_to) if lead.assigned_to else None,
        "name": lead.name, "phone": lead.phone, "business_type": lead.business_type,
        "city": lead.city, "source": lead.source, "source_url": lead.source_url,
        "contact_status": lead.contact_status, "contact_evidence": lead.contact_evidence,
        "pipeline_status": lead.pipeline_status, "notes": lead.notes,
        "created_at": lead.created_at, "updated_at": lead.updated_at,
    }


@router.get("/activities")
def list_activities(profile: CurrentProfile, db: Session = Depends(get_db)):
    result = []
    for activity in db.scalars(select(ProspectingActivity).order_by(ProspectingActivity.created_at)).all():
        try:
            _, context = _activity_context(activity.id, profile, db)
        except HTTPException as exc:
            if exc.status_code in (403, 404):
                continue
            raise
        if "activity.read" not in _permissions(activity, context):
            continue
        result.append({"id": str(activity.id), "workspace_id": str(activity.workspace_id),
            "key": activity.key, "name": activity.name, "status": activity.status,
            "role": "owner" if context.is_owner else context.role, "profile_id": str(profile.id),
            "language": activity.language, "target_profile": activity.target_profile,
            "offers": activity.offers, "source_urls": activity.source_urls,
            "knowledge_text": activity.knowledge_text, "daily_new_limit": activity.daily_new_limit,
            "channel_label": activity.channel_label, "role_labels": activity.role_labels,
            "mode": activity.mode, "permissions": sorted(_permissions(activity, context))})
    return result


@router.get("/activities/{activity_id}/summary")
def activity_summary(activity_id: uuid.UUID, profile: CurrentProfile, db: Session = Depends(get_db)):
    activity, context = _activity_context(activity_id, profile, db)
    permissions = _permissions(activity, context)
    if not context.is_owner and not ({"reports.read", "reports.read_assigned"} & permissions):
        raise HTTPException(403, {"code": "prospecting_permission_denied", "permission": "reports.read"})
    query = select(ProspectingLead).where(ProspectingLead.activity_id == activity.id)
    if not context.is_owner and "leads.read_all" not in permissions:
        query = query.where(ProspectingLead.assigned_to == profile.id)
    rows = db.execute(query.with_only_columns(
        ProspectingLead.pipeline_status, ProspectingLead.contact_status, func.count()
    ).group_by(ProspectingLead.pipeline_status, ProspectingLead.contact_status)).all()
    total = sum(row[2] for row in rows)
    qualified = sum(row[2] for row in rows if row[0] == "qualified")
    appointments = sum(row[2] for row in rows if row[0] == "appointment")
    customers = sum(row[2] for row in rows if row[0] in {"installed", "customer"})
    opted_out = sum(row[2] for row in rows if row[1] == "opted_out")
    start = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
    created_today_query = select(func.count()).select_from(ProspectingLead).where(
        ProspectingLead.activity_id == activity.id, ProspectingLead.created_at >= start)
    if not context.is_owner and "leads.read_all" not in permissions:
        created_today_query = created_today_query.where(ProspectingLead.assigned_to == profile.id)
    created_today = db.scalar(created_today_query) or 0
    scoped_to_assigned = not context.is_owner and "leads.read_all" not in permissions
    return {"activity_id": str(activity.id), "total": total, "qualified": qualified,
        "appointments": appointments, "customers": customers, "opted_out": opted_out,
        "created_today": created_today, "daily_new_limit": activity.daily_new_limit,
        "remaining_today": None if scoped_to_assigned else max(0, activity.daily_new_limit - created_today)}


@router.get("/activities/{activity_id}/leads")
def list_leads(activity_id: uuid.UUID, profile: CurrentProfile, db: Session = Depends(get_db),
               q: str = Query(default="", max_length=120),
               limit: int = Query(default=100, ge=1, le=500)):
    activity, context = _activity_context(activity_id, profile, db)
    permissions = _permissions(activity, context)
    if "leads.read_all" not in permissions and "leads.read_assigned" not in permissions:
        raise HTTPException(403, {"code": "prospecting_permission_denied", "permission": "leads.read"})
    query = select(ProspectingLead).where(ProspectingLead.activity_id == activity.id)
    if not context.is_owner and "leads.read_all" not in permissions:
        query = query.where(ProspectingLead.assigned_to == profile.id)
    if q.strip():
        needle = f"%{q.strip()}%"
        query = query.where(or_(ProspectingLead.name.ilike(needle), ProspectingLead.phone.ilike(needle),
            ProspectingLead.city.ilike(needle), ProspectingLead.business_type.ilike(needle)))
    rows = db.scalars(query.order_by(ProspectingLead.updated_at.desc()).limit(limit)).all()
    return [_lead_data(row) for row in rows]


@router.post("/leads", status_code=status.HTTP_201_CREATED)
def create_lead(payload: ProspectingLeadCreate, profile: CurrentProfile,
                db: Session = Depends(get_db)):
    activity, context = _activity_context(payload.activity_id, profile, db)
    context = _fresh_write_context(activity.workspace_id, profile, db, "workspace.read")
    activity = db.scalar(select(ProspectingActivity).where(
        ProspectingActivity.id == activity.id).with_for_update())
    if activity is None:
        raise HTTPException(404, "Activité de prospection introuvable.")
    permissions = _permissions(activity, context)
    _require(activity, context, "leads.create")
    if activity.status == "paused":
        raise HTTPException(409, "Cette activité est en pause.")
    if payload.contact_status not in CONTACT_STATUSES:
        raise HTTPException(422, "Statut de contact invalide.")
    number = _phone(payload.phone)
    if db.scalar(select(ProspectingLead.id).where(
        ProspectingLead.activity_id == activity.id, ProspectingLead.phone == number)):
        raise HTTPException(409, "Ce numéro est déjà enregistré dans cette activité.")
    start = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
    count = db.scalar(select(func.count()).select_from(ProspectingLead).where(
        ProspectingLead.activity_id == activity.id, ProspectingLead.created_at >= start)) or 0
    if count >= activity.daily_new_limit:
        raise HTTPException(429, {"code": "prospecting_daily_limit_reached",
                                  "message": "Le plafond quotidien de nouveaux prospects est atteint."})
    if payload.contact_status == "granted" and not payload.contact_evidence:
        raise HTTPException(422, "La preuve de l’accord est obligatoire.")
    assigned_to = payload.assigned_to
    if not context.is_owner and "leads.assign" not in permissions:
        if assigned_to not in (None, profile.id):
            raise HTTPException(403, {"code": "prospecting_assignment_denied"})
        assigned_to = profile.id
    if assigned_to and assigned_to != context.owner_user_id:
        membership = db.scalar(select(WorkspaceMember.id).where(
            WorkspaceMember.workspace_id == activity.workspace_id,
            WorkspaceMember.user_id == assigned_to, WorkspaceMember.status == "active"))
        if membership is None:
            raise HTTPException(422, "Le responsable choisi n’est pas membre actif de cette activité.")
    lead = ProspectingLead(activity_id=activity.id, created_by=profile.id, assigned_to=assigned_to,
        name=payload.name.strip(), phone=number, business_type=payload.business_type,
        city=payload.city, source=payload.source, source_url=payload.source_url,
        contact_status=payload.contact_status, contact_evidence=payload.contact_evidence,
        notes=payload.notes)
    db.add(lead)
    db.commit()
    db.refresh(lead)
    return _lead_data(lead)


@router.patch("/leads/{lead_id}")
def update_lead(lead_id: uuid.UUID, payload: ProspectingLeadPatch,
                profile: CurrentProfile, db: Session = Depends(get_db)):
    lead = db.get(ProspectingLead, lead_id)
    if lead is None:
        raise HTTPException(404, "Prospect introuvable.")
    activity, context = _activity_context(lead.activity_id, profile, db)
    context = _fresh_write_context(activity.workspace_id, profile, db, "workspace.read")
    activity = db.scalar(select(ProspectingActivity).where(
        ProspectingActivity.id == activity.id).with_for_update())
    if activity is None:
        raise HTTPException(404, "Activité de prospection introuvable.")
    lead = db.scalar(select(ProspectingLead).where(
        ProspectingLead.id == lead_id,
        ProspectingLead.activity_id == activity.id).with_for_update())
    if lead is None:
        raise HTTPException(404, "Prospect introuvable.")
    permissions = _permissions(activity, context)
    if not context.is_owner and "leads.update_all" not in permissions:
        if "leads.update_assigned" not in permissions or lead.assigned_to != profile.id:
            raise HTTPException(403, {"code": "prospecting_permission_denied", "permission": "leads.update"})
    values = payload.model_dump(exclude_unset=True)
    if values.get("contact_status") is not None and values["contact_status"] not in CONTACT_STATUSES:
        raise HTTPException(422, "Statut de contact invalide.")
    if lead.contact_status == "opted_out" and values.get("contact_status", "opted_out") != "opted_out":
        raise HTTPException(409, "Un opt-out enregistré ne peut pas être annulé dans le CRM.")
    if values.get("pipeline_status") is not None and values["pipeline_status"] not in PIPELINE_STATUSES:
        raise HTTPException(422, "Étape de prospection invalide.")
    if values.get("contact_status", lead.contact_status) == "granted" and not values.get("contact_evidence", lead.contact_evidence):
        raise HTTPException(422, "La preuve de l’accord est obligatoire.")
    if "assigned_to" in values:
        if not context.is_owner and "leads.assign" not in permissions:
            raise HTTPException(403, {"code": "prospecting_permission_denied", "permission": "leads.assign"})
        assigned_to = values["assigned_to"]
        if assigned_to and assigned_to != context.owner_user_id:
            active = db.scalar(select(WorkspaceMember.id).where(
                WorkspaceMember.workspace_id == activity.workspace_id,
                WorkspaceMember.user_id == assigned_to, WorkspaceMember.status == "active"))
            if active is None:
                raise HTTPException(422, "Le responsable choisi n’est pas membre actif de cette activité.")
    if "phone" in values and values["phone"]:
        normalized = _phone(values["phone"])
        duplicate = db.scalar(select(ProspectingLead.id).where(
            ProspectingLead.activity_id == activity.id,
            ProspectingLead.phone == normalized,
            ProspectingLead.id != lead.id))
        if duplicate:
            raise HTTPException(409, "Ce numéro est déjà enregistré dans cette activité.")
        values["phone"] = normalized
    for key, value in values.items():
        setattr(lead, key, value)
    lead.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(lead)
    return _lead_data(lead)


@router.delete("/leads/{lead_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_lead(lead_id: uuid.UUID, profile: CurrentProfile, db: Session = Depends(get_db)):
    lead = db.get(ProspectingLead, lead_id)
    if lead is None:
        return Response(status_code=status.HTTP_204_NO_CONTENT)
    activity, context = _activity_context(lead.activity_id, profile, db)
    context = _fresh_write_context(activity.workspace_id, profile, db, "workspace.read")
    activity = db.scalar(select(ProspectingActivity).where(
        ProspectingActivity.id == activity.id).with_for_update())
    if activity is None:
        raise HTTPException(404, "Activité de prospection introuvable.")
    lead = db.scalar(select(ProspectingLead).where(
        ProspectingLead.id == lead_id,
        ProspectingLead.activity_id == activity.id).with_for_update())
    if lead is None:
        raise HTTPException(404, "Prospect introuvable.")
    _require(activity, context, "leads.delete")
    db.delete(lead)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
