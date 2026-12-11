"""Workspace-scoped operational tools for GLUCK ONE business domains."""
from datetime import datetime, timezone
from decimal import Decimal, ROUND_HALF_UP
import uuid

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import ValidationError
from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.db import get_db
from app.domain_schemas import (
    DOMAIN_LABELS, DomainRecordCreate, DomainRecordPatch,
    RECORD_LABELS, RECORD_MODELS,
)
from app.models import Product, Sale, Workspace, WorkspaceDomainRecord, WorkspaceMember
from app.plans import STANDARD_OR_HIGHER_PLAN_CODES, assert_limit, state_for_workspace
from app.workspace_routes import (
    ActiveWorkspace, _fresh_write_context, require_workspace_permission,
)


router = APIRouter(prefix="/api/v1/domain", tags=["outils métier"])

PREMIUM_DOMAIN_FEATURES = {
    "restaurant": "workspace_restaurant",
    "hospitality": "workspace_hospitality",
    "import_export": "workspace_import_export",
}

DOMAIN_DESCRIPTIONS = {
    "family": "Budgets et tâches du foyer, sans comptabilité réglementaire.",
    "business": "Contacts et devis en complément des ventes, achats et stocks existants.",
    "agriculture": "Parcelles, cycles de culture, travaux et récoltes.",
    "livestock": "Registre extensible de toutes les espèces, lots, éclosions, santé observée et bien-être.",
    "restaurant": "Menus, recettes, commandes de service liées aux ventes et contrôles consignés.",
    "hospitality": "Chambres, réservations sans chevauchement et maintenance.",
    "import_export": "Expéditions, coûts convertis à partir d’un taux saisi et références documentaires.",
}


def _workspace_domain(workspace_id: uuid.UUID, db: Session) -> str:
    workspace = db.get(Workspace, workspace_id)
    if workspace is None:
        raise HTTPException(404, "Espace introuvable.")
    return workspace.workspace_type


def _require_domain(domain: str, workspace_id: uuid.UUID, db: Session) -> None:
    if domain not in RECORD_MODELS:
        raise HTTPException(404, "Outil métier introuvable.")
    if _workspace_domain(workspace_id, db) != domain:
        raise HTTPException(404, "Outil métier introuvable dans cet espace.")
    required_feature = PREMIUM_DOMAIN_FEATURES.get(domain)
    if required_feature:
        state = state_for_workspace(workspace_id, db)
        if (state.plan.code not in STANDARD_OR_HIGHER_PLAN_CODES
                or not state.plan.features.get(required_feature, False)):
            raise HTTPException(403, {
                "code": "plan_required",
                "feature": required_feature,
                "minimum_plan": "standard",
                "message": "Les outils de ce domaine nécessitent une formule Standard ou Complet.",
            })


def _validate_payload(domain: str, record_type: str, raw_data: dict) -> dict:
    model = RECORD_MODELS.get(domain, {}).get(record_type)
    if model is None:
        raise HTTPException(422, {"code": "unknown_domain_record_type",
                                  "message": "Ce type de fiche n’est pas disponible dans cet espace."})
    try:
        value = model.model_validate(raw_data).model_dump(mode="json")
    except ValidationError as exc:
        raise HTTPException(422, {"code": "invalid_domain_record",
                                  "errors": exc.errors(include_url=False)}) from exc

    if record_type in {"quote", "service_order"}:
        total = sum((Decimal(line["quantity"]) * line["unit_price"]
                     for line in value["lines"]), Decimal("0"))
        value["total_amount"] = int(total.quantize(Decimal("1"), rounding=ROUND_HALF_UP))
    elif record_type == "hatchery_batch":
        eggs_set = value["eggs_set"]
        fertile = value["eggs_fertile"]
        value["fertility_rate_percent"] = round(fertile * 100 / eggs_set, 2)
        value["hatch_rate_of_fertile_percent"] = round(
            value["chicks_hatched"] * 100 / fertile, 2) if fertile else 0.0
        value["chicks_surviving_at_arrival"] = (
            value["chicks_hatched"] - value["chicks_dead_on_arrival"])
    elif record_type == "shipment_cost":
        rate = value["exchange_rate_to_xof"]
        if value["currency_code"] == "XOF":
            rate = "1"
            value["exchange_rate_to_xof"] = rate
        value["amount_xof_estimate"] = int(
            (Decimal(value["amount"]) * Decimal(rate)).quantize(
                Decimal("1"), rounding=ROUND_HALF_UP))
    return value


def _require_record_reference(db: Session, workspace_id: uuid.UUID, record_id,
                              expected_type: str) -> None:
    try:
        parsed_id = uuid.UUID(str(record_id))
    except (ValueError, TypeError) as exc:
        raise HTTPException(422, {"code": "invalid_domain_reference",
                                  "message": "Une référence métier est invalide."}) from exc
    row = db.scalar(select(WorkspaceDomainRecord.id).where(
        WorkspaceDomainRecord.id == parsed_id,
        WorkspaceDomainRecord.workspace_id == workspace_id,
        WorkspaceDomainRecord.record_type == expected_type,
        WorkspaceDomainRecord.archived.is_(False)))
    if row is None:
        raise HTTPException(422, {"code": "domain_reference_unavailable",
                                  "message": "Une fiche référencée est absente de cet espace ou indisponible."})


def _validate_references(db: Session, workspace_id: uuid.UUID, domain: str,
                         record_type: str, data: dict) -> None:
    record_refs = {
        ("agriculture", "crop_cycle", "plot_id"): "plot",
        ("agriculture", "activity", "crop_cycle_id"): "crop_cycle",
        ("agriculture", "harvest", "crop_cycle_id"): "crop_cycle",
        ("livestock", "animal", "parent_ids"): "animal",
        ("livestock", "breeding_event", "dam_id"): "animal",
        ("livestock", "breeding_event", "sire_id"): "animal",
        ("livestock", "health_observation", "animal_id"): "animal",
        ("livestock", "health_observation", "group_id"): "__livestock_group__",
        ("livestock", "welfare_check", "animal_id"): "animal",
        ("livestock", "welfare_check", "group_id"): "__livestock_group__",
        ("livestock", "feed_log", "animal_id"): "animal",
        ("livestock", "feed_log", "group_id"): "__livestock_group__",
        ("livestock", "production_log", "animal_id"): "animal",
        ("livestock", "production_log", "group_id"): "__livestock_group__",
        ("restaurant", "service_order", "sale_id"): "__sale__",
        ("hospitality", "reservation", "room_id"): "room",
        ("hospitality", "maintenance", "room_id"): "room",
        ("import_export", "shipment_cost", "shipment_id"): "shipment",
        ("import_export", "trade_document", "shipment_id"): "shipment",
    }
    for (expected_domain, expected_record_type, field), target_type in record_refs.items():
        if (domain, record_type) != (expected_domain, expected_record_type):
            continue
        references = data.get(field) or []
        if not isinstance(references, list):
            references = [references]
        for reference in references:
            if target_type == "__sale__":
                try:
                    parsed_id = uuid.UUID(str(reference))
                except (ValueError, TypeError) as exc:
                    raise HTTPException(422, {"code": "invalid_domain_reference",
                        "message": "La vente liée est invalide."}) from exc
                sale_id = db.scalar(select(Sale.id).where(
                    Sale.id == parsed_id, Sale.workspace_id == workspace_id))
                if sale_id is None:
                    raise HTTPException(422, {"code": "domain_reference_unavailable",
                        "message": "La vente liée doit appartenir à cet espace."})
            elif target_type == "__livestock_group__":
                parsed_id = uuid.UUID(str(reference))
                exists = db.scalar(select(WorkspaceDomainRecord.id).where(
                    WorkspaceDomainRecord.id == parsed_id,
                    WorkspaceDomainRecord.workspace_id == workspace_id,
                    WorkspaceDomainRecord.domain == "livestock",
                    WorkspaceDomainRecord.record_type.in_(("livestock_group", "poultry_batch")),
                    WorkspaceDomainRecord.archived.is_(False)))
                if exists is None:
                    raise HTTPException(422, {"code": "domain_reference_unavailable",
                        "message": "Le lot référencé est absent de cet espace ou indisponible."})
            else:
                _require_record_reference(db, workspace_id, reference, target_type)

    if domain == "family" and record_type == "task" and data.get("assigned_member_id"):
        member_id = uuid.UUID(data["assigned_member_id"])
        exists = db.scalar(select(WorkspaceMember.id).where(
            WorkspaceMember.id == member_id,
            WorkspaceMember.workspace_id == workspace_id,
            WorkspaceMember.status == "active"))
        if exists is None:
            raise HTTPException(422, {"code": "domain_reference_unavailable",
                "message": "La personne affectée ne fait pas partie de cet espace."})

    if domain == "restaurant" and record_type == "recipe":
        product_ids = [ingredient.get("product_id") for ingredient in data["ingredients"]
                       if ingredient.get("product_id")]
        for product_id in product_ids:
            exists = db.scalar(select(Product.id).where(
                Product.id == uuid.UUID(product_id), Product.workspace_id == workspace_id))
            if exists is None:
                raise HTTPException(422, {"code": "domain_reference_unavailable",
                    "message": "Un ingrédient référencé n’appartient pas à cet espace."})


def _ensure_unique_key(db: Session, workspace_id: uuid.UUID, domain: str,
                       record_type: str, data: dict, *, exclude_id=None) -> None:
    unique_field = None
    if (domain, record_type) == ("hospitality", "room"):
        unique_field = "room_code"
    elif (domain, record_type) == ("livestock", "animal"):
        unique_field = "identification"
    if not unique_field or not data.get(unique_field):
        return
    rows = db.scalars(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.workspace_id == workspace_id,
        WorkspaceDomainRecord.domain == domain,
        WorkspaceDomainRecord.record_type == record_type,
        WorkspaceDomainRecord.archived.is_(False))).all()
    wanted = data[unique_field].strip().casefold()
    if any(row.id != exclude_id and str((row.data or {}).get(unique_field, "")).strip().casefold() == wanted
           for row in rows):
        raise HTTPException(409, {"code": "domain_identifier_exists",
            "message": "Cet identifiant est déjà utilisé dans cet espace."})


def _validate_reservation_room(db: Session, workspace_id: uuid.UUID, data: dict,
                               *, exclude_id=None) -> None:
    room = db.scalar(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.id == uuid.UUID(data["room_id"]),
        WorkspaceDomainRecord.workspace_id == workspace_id,
        WorkspaceDomainRecord.domain == "hospitality",
        WorkspaceDomainRecord.record_type == "room",
        WorkspaceDomainRecord.archived.is_(False)))
    if room is None:
        raise HTTPException(422, {"code": "domain_reference_unavailable",
            "message": "La chambre référencée n’existe pas dans cet espace."})
    if room.data.get("status") != "available":
        raise HTTPException(409, {"code": "room_unavailable",
            "message": "Cette chambre est en maintenance ou hors service."})
    active_statuses = {"pending", "confirmed", "checked_in"}
    reservations = db.scalars(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.workspace_id == workspace_id,
        WorkspaceDomainRecord.domain == "hospitality",
        WorkspaceDomainRecord.record_type == "reservation",
        WorkspaceDomainRecord.archived.is_(False))).all()
    arrival = data["arrival_date"]
    departure = data["departure_date"]
    for existing in reservations:
        if existing.id == exclude_id:
            continue
        other = existing.data or {}
        if (other.get("room_id") == data["room_id"]
                and other.get("status") in active_statuses
                and arrival < other.get("departure_date", "")
                and other.get("arrival_date", "") < departure):
            raise HTTPException(409, {"code": "reservation_overlap",
                "message": "La chambre a déjà une réservation sur tout ou partie de ces dates."})


def _prepare_data(db: Session, workspace_id: uuid.UUID, domain: str,
                  record_type: str, raw_data: dict, *, exclude_id=None) -> dict:
    data = _validate_payload(domain, record_type, raw_data)
    _validate_references(db, workspace_id, domain, record_type, data)
    _ensure_unique_key(db, workspace_id, domain, record_type, data, exclude_id=exclude_id)
    if domain == "hospitality" and record_type == "reservation":
        _validate_reservation_room(db, workspace_id, data, exclude_id=exclude_id)
    return data


def _read_record(row: WorkspaceDomainRecord) -> dict:
    return {
        "id": str(row.id), "workspace_id": str(row.workspace_id),
        "domain": row.domain, "record_type": row.record_type,
        "title": row.title, "occurred_at": row.occurred_at,
        "data": row.data, "revision": row.revision, "archived": row.archived,
        "created_by": str(row.created_by), "created_at": row.created_at,
        "updated_at": row.updated_at,
    }


def _idempotent_replay(db: Session, workspace_id: uuid.UUID,
                       payload: DomainRecordCreate, domain: str, data: dict):
    if payload.idempotency_key is None:
        return None
    existing = db.scalar(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.workspace_id == workspace_id,
        WorkspaceDomainRecord.idempotency_key == payload.idempotency_key))
    if existing is None:
        return None
    same = (existing.domain == domain and existing.record_type == payload.record_type
            and existing.title == payload.title and existing.data == data)
    if not same:
        raise HTTPException(409, {"code": "idempotency_key_reused",
            "message": "Cette clé d’idempotence a déjà servi pour une autre fiche."})
    return _read_record(existing)


@router.get("/catalog")
def domain_catalog(profile: CurrentProfile, workspace: ActiveWorkspace,
                   db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "workspace.read")
    domain = _workspace_domain(workspace.id, db)
    if domain not in RECORD_MODELS:
        return {"workspace_id": str(workspace.id), "domain": domain, "modules": []}
    _require_domain(domain, workspace.id, db)
    record_types = []
    for code, model in RECORD_MODELS[domain].items():
        record_types.append({"code": code, "label": RECORD_LABELS[domain][code],
                             "fields": list(model.model_fields),
                             "schema": model.model_json_schema()})
    return {"workspace_id": str(workspace.id), "domain": domain,
            "label": DOMAIN_LABELS[domain], "description": DOMAIN_DESCRIPTIONS[domain],
            "modules": record_types}


@router.get("/records")
def list_domain_records(profile: CurrentProfile, workspace: ActiveWorkspace,
                        db: Session = Depends(get_db),
                        record_type: str | None = Query(default=None, max_length=48),
                        include_archived: bool = False,
                        limit: int = Query(default=100, ge=1, le=200),
                        offset: int = Query(default=0, ge=0, le=100_000)):
    require_workspace_permission(workspace, "workspace.read")
    domain = _workspace_domain(workspace.id, db)
    if domain not in RECORD_MODELS:
        return []
    _require_domain(domain, workspace.id, db)
    if record_type and record_type not in RECORD_MODELS[domain]:
        raise HTTPException(422, "Ce type de fiche n’existe pas dans ce domaine.")
    query = select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.workspace_id == workspace.id,
        WorkspaceDomainRecord.domain == domain)
    if record_type:
        query = query.where(WorkspaceDomainRecord.record_type == record_type)
    if not include_archived:
        query = query.where(WorkspaceDomainRecord.archived.is_(False))
    rows = db.scalars(query.order_by(WorkspaceDomainRecord.created_at.desc(),
        WorkspaceDomainRecord.id).limit(limit).offset(offset)).all()
    return [_read_record(row) for row in rows]


@router.post("/records", status_code=201)
def create_domain_record(payload: DomainRecordCreate, profile: CurrentProfile,
                         workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace.id, profile, db, "workspace.settings.manage")
    domain = _workspace_domain(context.id, db)
    _require_domain(domain, context.id, db)
    data = _prepare_data(db, context.id, domain, payload.record_type, payload.data)
    replay = _idempotent_replay(db, context.id, payload, domain, data)
    if replay is not None:
        return replay
    assert_limit(profile, db, "operations", context.id)
    now = datetime.now(timezone.utc)
    row = WorkspaceDomainRecord(
        workspace_id=context.id, created_by=profile.id, domain=domain,
        record_type=payload.record_type, title=payload.title.strip(),
        occurred_at=payload.occurred_at or now, data=data,
        idempotency_key=payload.idempotency_key)
    db.add(row)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        replay = _idempotent_replay(db, context.id, payload, domain, data)
        if replay is not None:
            return replay
        raise HTTPException(409, {"code": "domain_record_conflict",
            "message": "La fiche n’a pas pu être créée à cause d’un conflit. Réessayez."}) from exc
    db.refresh(row)
    return _read_record(row)


@router.get("/records/{record_id}")
def read_domain_record(record_id: uuid.UUID, profile: CurrentProfile,
                       workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "workspace.read")
    domain = _workspace_domain(workspace.id, db)
    _require_domain(domain, workspace.id, db)
    row = db.scalar(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.id == record_id,
        WorkspaceDomainRecord.workspace_id == workspace.id,
        WorkspaceDomainRecord.domain == domain))
    if row is None:
        raise HTTPException(404, "Fiche introuvable.")
    return _read_record(row)


@router.patch("/records/{record_id}")
def update_domain_record(record_id: uuid.UUID, payload: DomainRecordPatch,
                         profile: CurrentProfile, workspace: ActiveWorkspace,
                         db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace.id, profile, db, "workspace.settings.manage")
    domain = _workspace_domain(context.id, db)
    _require_domain(domain, context.id, db)
    row = db.scalar(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.id == record_id,
        WorkspaceDomainRecord.workspace_id == context.id,
        WorkspaceDomainRecord.domain == domain).with_for_update())
    if row is None:
        raise HTTPException(404, "Fiche introuvable.")
    if row.revision != payload.expected_revision:
        raise HTTPException(409, {"code": "domain_record_revision_conflict",
            "current_revision": row.revision,
            "message": "La fiche a changé depuis sa dernière lecture. Rechargez-la avant de modifier."})
    if row.archived:
        raise HTTPException(409, {"code": "domain_record_archived",
            "message": "Cette fiche est archivée et ne peut plus être modifiée."})
    changes = payload.model_dump(exclude={"expected_revision"}, exclude_unset=True)
    if "data" in changes:
        changes["data"] = _prepare_data(db, context.id, domain, row.record_type,
                                        changes["data"], exclude_id=row.id)
    now = datetime.now(timezone.utc)
    result = db.execute(update(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.id == row.id,
        WorkspaceDomainRecord.workspace_id == context.id,
        WorkspaceDomainRecord.revision == payload.expected_revision).values(
            **changes, revision=WorkspaceDomainRecord.revision + 1,
            updated_at=now))
    if result.rowcount != 1:
        db.rollback()
        raise HTTPException(409, {"code": "domain_record_revision_conflict",
            "message": "La fiche a changé depuis sa dernière lecture. Rechargez-la avant de modifier."})
    db.commit()
    refreshed = db.scalar(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.id == record_id,
        WorkspaceDomainRecord.workspace_id == context.id))
    return _read_record(refreshed)


@router.delete("/records/{record_id}")
def archive_domain_record(record_id: uuid.UUID, profile: CurrentProfile,
                          workspace: ActiveWorkspace,
                          expected_revision: int = Query(ge=1),
                          db: Session = Depends(get_db)):
    context = _fresh_write_context(workspace.id, profile, db, "workspace.settings.manage")
    domain = _workspace_domain(context.id, db)
    _require_domain(domain, context.id, db)
    row = db.scalar(select(WorkspaceDomainRecord).where(
        WorkspaceDomainRecord.id == record_id,
        WorkspaceDomainRecord.workspace_id == context.id,
        WorkspaceDomainRecord.domain == domain).with_for_update())
    if row is None:
        raise HTTPException(404, "Fiche introuvable.")
    if row.revision != expected_revision:
        raise HTTPException(409, {"code": "domain_record_revision_conflict",
            "current_revision": row.revision,
            "message": "La fiche a changé depuis sa dernière lecture."})
    if not row.archived:
        row.archived = True
        row.revision += 1
        row.updated_at = datetime.now(timezone.utc)
        db.commit()
        db.refresh(row)
    else:
        db.rollback()
    return _read_record(row)
