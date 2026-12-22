import uuid
from datetime import datetime, timedelta, timezone

import pytest
from fastapi import HTTPException

from app.domain_routes import (
    _require_domain, _validate_payload, archive_domain_record,
    create_domain_record, list_domain_records, read_domain_record,
    update_domain_record,
)
from app.domain_schemas import DomainRecordCreate, DomainRecordPatch
from app.models import (
    Profile, Role, Subscription, SubscriptionPlan, SubscriptionStatus,
    Workspace, WorkspaceMember, WorkspaceRolePermission, WorkspaceType,
    WorkspaceDomainRecord,
)
from app.plans import DEFAULT_PLANS, quota_usage, state_for_workspace
from app.workspace_routes import ROLE_PERMISSIONS, WorkspaceContext


def _workspace(db, workspace_type: str, *, plan_code: str | None = None,
               features: dict | None = None):
    user = Profile(id=uuid.uuid4(), full_name="Propriétaire métier", role=Role.merchant)
    db.add(user)
    if db.get(WorkspaceType, workspace_type) is None:
        db.add(WorkspaceType(code=workspace_type, label=workspace_type, enabled=True))
    db.flush()
    workspace = Workspace(workspace_type=workspace_type, name="Espace de test",
        owner_user_id=user.id, created_by=user.id)
    db.add(workspace)
    db.flush()
    db.add(WorkspaceMember(workspace_id=workspace.id, user_id=user.id,
        role="admin", status="active", invited_by=user.id,
        joined_at=datetime.now(timezone.utc)))
    for role, permissions in ROLE_PERMISSIONS.items():
        for permission in permissions:
            db.merge(WorkspaceRolePermission(role=role, permission_key=permission, allowed=True))
    if plan_code:
        base = DEFAULT_PLANS[plan_code]
        selected_features = dict(base.features if features is None else features)
        if db.get(SubscriptionPlan, plan_code) is None:
            db.add(SubscriptionPlan(code=plan_code, label=base.label,
                monthly_price=base.monthly_price, billing_period=base.billing_period,
                period_months=base.period_months, sort_order=base.sort_order,
                max_products=base.max_products, max_operations_month=base.max_operations_month,
                max_open_credits=base.max_open_credits, history_days=base.history_days,
                voice_minutes=base.voice_minutes, max_members=base.max_members,
                owner_counts_toward_member_limit=base.owner_counts_toward_member_limit,
                features=selected_features, active=True))
        started = datetime.now(timezone.utc) - timedelta(minutes=1)
        db.add(Subscription(user_id=user.id, workspace_id=workspace.id,
            plan_code=plan_code, status=SubscriptionStatus.active,
            started_at=started, expires_at=started + timedelta(days=30), grace_days=0))
    db.commit()
    context = WorkspaceContext(workspace.id, user.id, "owner", True,
                               frozenset(ROLE_PERMISSIONS["admin"]))
    return user, workspace, context


def _create(db, user, context, record_type, title, data, idempotency_key=None):
    return create_domain_record(DomainRecordCreate(record_type=record_type,
        title=title, data=data, idempotency_key=idempotency_key), user, context, db)


def test_family_budget_records_are_workspace_scoped_idempotent_and_revisable(database):
    db = database()
    user, _, context = _workspace(db, "family")
    key = uuid.uuid4()
    created = _create(db, user, context, "budget", "Budget alimentation", {
        "period_start": "2026-11-01", "period_end": "2026-11-30",
        "category": "food", "planned_amount": 45000,
    }, key)
    replay = _create(db, user, context, "budget", "Budget alimentation", {
        "period_start": "2026-11-01", "period_end": "2026-11-30",
        "category": "food", "planned_amount": 45000,
    }, key)
    assert replay["id"] == created["id"]
    assert len(list_domain_records(user, context, db, "budget", False, 100, 0)) == 1

    changed = update_domain_record(uuid.UUID(created["id"]), DomainRecordPatch(
        expected_revision=1, title="Budget foyer"), user, context, db)
    assert changed["revision"] == 2 and changed["title"] == "Budget foyer"
    with pytest.raises(HTTPException) as stale:
        update_domain_record(uuid.UUID(created["id"]), DomainRecordPatch(
            expected_revision=1, title="Écriture obsolète"), user, context, db)
    assert stale.value.status_code == 409
    archived = archive_domain_record(uuid.UUID(created["id"]), user, context, 2, db)
    assert archived["archived"] is True and archived["revision"] == 3
    assert db.get(WorkspaceDomainRecord, uuid.UUID(created["id"])) is not None
    db.close()


def test_domain_records_count_toward_the_workspaces_monthly_operation_quota(database):
    db = database()
    user, workspace, context = _workspace(db, "family", plan_code="basic")
    db.get(SubscriptionPlan, "basic").max_operations_month = 1
    db.commit()
    key = uuid.uuid4()
    data = {"period_start": "2026-11-01", "period_end": "2026-11-30",
            "category": "food", "planned_amount": 5000}
    first = _create(db, user, context, "budget", "Budget", data, key)
    assert _create(db, user, context, "budget", "Budget", data, key)["id"] == first["id"]
    state = state_for_workspace(workspace.id, db)
    assert quota_usage(user, db, state, workspace.id)["operations_month"]["used"] == 1
    with pytest.raises(HTTPException) as quota:
        _create(db, user, context, "task", "Courses", {
            "category": "shopping", "status": "open",
        })
    assert quota.value.status_code == 403
    assert quota.value.detail["code"] == "plan_limit_reached"
    db.close()


def test_domain_record_cannot_be_read_from_another_workspace(database):
    db = database()
    first_user, first_workspace, first_context = _workspace(db, "business")
    record = _create(db, first_user, first_context, "contact", "Fournisseur local", {
        "contact_type": "supplier", "display_name": "Coopérative locale",
    })
    second_user, _, second_context = _workspace(db, "business")
    with pytest.raises(HTTPException) as denied:
        read_domain_record(uuid.UUID(record["id"]), second_user, second_context, db)
    assert denied.value.status_code == 404
    assert str(first_workspace.id) == record["workspace_id"]
    db.close()


def test_agriculture_requires_same_workspace_plot_and_keeps_separate_records(database):
    db = database()
    user, workspace, context = _workspace(db, "agriculture")
    plot = _create(db, user, context, "plot", "Parcelle Nord", {
        "area": "1.25", "area_unit": "ha", "status": "active",
    })
    cycle = _create(db, user, context, "crop_cycle", "Sorgho 2026", {
        "plot_id": plot["id"], "crop": "Sorgho", "sowing_date": "2026-06-01",
        "expected_harvest_date": "2026-10-15", "status": "active",
    })
    harvest = _create(db, user, context, "harvest", "Récolte sorgho", {
        "crop_cycle_id": cycle["id"], "harvested_at": "2026-10-15T09:00:00Z",
        "quantity": "820.5", "unit": "kg",
    })
    assert harvest["data"]["quantity"] == "820.5"
    assert harvest["workspace_id"] == str(workspace.id)
    db.close()


def test_livestock_supports_custom_species_welfare_and_hatchery_math(database):
    db = database()
    user, _, context = _workspace(db, "livestock")
    animal = _create(db, user, context, "animal", "Lapine Bella", {
        "identification": "LAP-001", "species_code": "rabbit",
        "species_name": "Lapin", "purpose": "breeding", "sex": "female",
    })
    check = _create(db, user, context, "welfare_check", "Contrôle de Bella", {
        "animal_id": animal["id"], "checked_at": "2026-11-05T08:00:00Z",
        "clean_water_available": True, "feed_available": True,
        "shelter_condition": 4, "space_condition": 4,
    })
    assert check["data"]["animal_id"] == animal["id"]
    group = _create(db, user, context, "livestock_group", "Troupeau caprin", {
        "species_code": "caprine", "species_name": "Chèvre",
        "purpose": "dairy", "started_on": "2026-01-01", "initial_count": 12,
        "housing_system": "enclos ventilé",
    })
    feed = _create(db, user, context, "feed_log", "Alimentation du troupeau", {
        "group_id": group["id"], "given_at": "2026-11-05T07:00:00Z",
        "feed_name": "Fourrage", "quantity": "25", "unit": "kg",
    })
    assert feed["data"]["group_id"] == group["id"]

    hatchery = _validate_payload("livestock", "hatchery_batch", {
        "species_code": "chicken", "set_on": "2026-10-01", "eggs_set": 100,
        "eggs_fertile": 80, "chicks_hatched": 72,
        "chicks_dead_on_arrival": 2, "eggs_unhatched": 8,
    })
    assert hatchery["fertility_rate_percent"] == 80.0
    assert hatchery["hatch_rate_of_fertile_percent"] == 90.0
    assert hatchery["chicks_surviving_at_arrival"] == 70
    with pytest.raises(HTTPException) as bad_counts:
        _validate_payload("livestock", "hatchery_batch", {
            "species_code": "chicken", "set_on": "2026-10-01", "eggs_set": 10,
            "eggs_fertile": 10, "chicks_hatched": 9, "eggs_unhatched": 2,
        })
    assert bad_counts.value.status_code == 422
    with pytest.raises(HTTPException) as bad_welfare:
        _validate_payload("livestock", "welfare_check", {
            "animal_id": animal["id"], "checked_at": "2026-11-05T08:00:00Z",
            "clean_water_available": True, "feed_available": True,
            "shelter_condition": 1, "space_condition": 1,
            "distress_signs": True,
        })
    assert bad_welfare.value.status_code == 422
    db.close()


def test_restaurant_and_import_export_tools_require_standard_and_calculate_totals(database):
    db = database()
    basic_features = {**DEFAULT_PLANS["basic"].features,
        "workspace_restaurant": True, "workspace_import_export": True}
    _, basic_restaurant, _ = _workspace(db, "restaurant", plan_code="basic",
                                        features=basic_features)
    with pytest.raises(HTTPException) as blocked:
        _require_domain("restaurant", basic_restaurant.id, db)
    assert blocked.value.status_code == 403

    user, _, context = _workspace(db, "restaurant", plan_code="standard")
    order = _create(db, user, context, "service_order", "Table 2", {
        "order_type": "dine_in", "status": "open", "table_reference": "2",
        "lines": [{"label": "Plat du jour", "quantity": "2", "unit_price": 2500}],
    })
    assert order["data"]["total_amount"] == 5000

    import_user, _, import_context = _workspace(db, "import_export", plan_code="standard")
    shipment = _create(db, import_user, import_context, "shipment", "Colis Dakar-Ouaga", {
        "direction": "import", "reference": "IMP-001", "origin_country": "SN",
        "destination_country": "BF", "shipping_method": "road",
        "declared_value": 100000, "currency_code": "XOF",
    })
    cost = _create(db, import_user, import_context, "shipment_cost", "Fret initial", {
        "shipment_id": shipment["id"], "cost_type": "freight", "amount": 100,
        "currency_code": "EUR", "exchange_rate_to_xof": "655.957",
        "incurred_at": "2026-11-01",
    })
    assert cost["data"]["amount_xof_estimate"] == 65596
    assert import_user.id != user.id and import_context.id != context.id
    db.close()


def test_hospitality_reservations_reject_overlaps_and_wrong_room_reference(database):
    db = database()
    user, _, context = _workspace(db, "hospitality", plan_code="standard")
    room = _create(db, user, context, "room", "Chambre 01", {
        "room_code": "01", "room_type": "standard", "capacity": 2,
        "nightly_rate": 15000, "status": "available",
    })
    first = _create(db, user, context, "reservation", "Séjour test", {
        "room_id": room["id"], "guest_name": "Client test",
        "arrival_date": "2026-12-01", "departure_date": "2026-12-04",
        "quoted_total": 45000, "status": "confirmed",
    })
    assert first["data"]["status"] == "confirmed"
    with pytest.raises(HTTPException) as overlap:
        _create(db, user, context, "reservation", "Chevauchement", {
            "room_id": room["id"], "guest_name": "Autre client",
            "arrival_date": "2026-12-03", "departure_date": "2026-12-05",
            "quoted_total": 30000, "status": "pending",
        })
    assert overlap.value.status_code == 409
    with pytest.raises(HTTPException) as wrong_workspace:
        _create(db, user, context, "reservation", "Mauvaise chambre", {
            "room_id": str(uuid.uuid4()), "guest_name": "Client test",
            "arrival_date": "2026-12-05", "departure_date": "2026-12-06",
            "quoted_total": 15000,
        })
    assert wrong_workspace.value.status_code == 422
    db.close()
