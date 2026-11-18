import uuid
from datetime import datetime, timedelta, timezone

import pytest
from fastapi import HTTPException

from app.domain_routes import (
    _require_domain, _validate_payload, archive_domain_record,
    create_domain_record, domain_summary, list_domain_records, read_domain_record,
    update_domain_record,
)
from app.domain_schemas import DomainRecordCreate, DomainRecordPatch
from app.models import (
    Profile, Role, Subscription, SubscriptionPlan, SubscriptionStatus,
    Workspace, WorkspaceMember, WorkspaceRolePermission, WorkspaceType,
    WorkspaceDomainRecord,
)
from app.plans import DEFAULT_PLANS, FEATURE_REGISTRY, quota_usage, state_for_workspace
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


def test_restaurant_and_import_export_tools_require_full_readiness_and_calculate_totals(database, monkeypatch):
    db = database()
    basic_features = {**DEFAULT_PLANS["basic"].features,
        "workspace_restaurant": True, "workspace_import_export": True}
    _, basic_restaurant, _ = _workspace(db, "restaurant", plan_code="basic",
                                        features=basic_features)
    with pytest.raises(HTTPException) as blocked:
        _require_domain("restaurant", basic_restaurant.id, db)
    assert blocked.value.status_code == 403

    user, restaurant_workspace, context = _workspace(db, "restaurant", plan_code="standard")
    with pytest.raises(HTTPException) as partial_blocked:
        _require_domain("restaurant", restaurant_workspace.id, db)
    assert partial_blocked.value.status_code == 403

    # Exercise the retained future-domain algorithms as if their entire client
    # workflow had reached the registry's released state.
    monkeypatch.setitem(FEATURE_REGISTRY["workspace_restaurant"], "technical_status", "available")
    monkeypatch.setitem(FEATURE_REGISTRY["workspace_import_export"], "technical_status", "available")
    standard = db.get(SubscriptionPlan, "standard")
    standard.features = {**standard.features, "workspace_restaurant": True,
                         "workspace_import_export": True}
    db.commit()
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


def test_hospitality_reservations_reject_overlaps_and_wrong_room_reference(database, monkeypatch):
    db = database()
    user, _, context = _workspace(db, "hospitality", plan_code="standard")
    with pytest.raises(HTTPException) as partial_blocked:
        _require_domain("hospitality", context.id, db)
    assert partial_blocked.value.status_code == 403
    monkeypatch.setitem(FEATURE_REGISTRY["workspace_hospitality"], "technical_status", "available")
    standard = db.get(SubscriptionPlan, "standard")
    standard.features = {**standard.features, "workspace_hospitality": True}
    db.commit()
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


def test_association_domain_is_available_on_basic_and_gates_discovery(database):
    db = database()
    _, discovery_workspace, _ = _workspace(db, "association")
    with pytest.raises(HTTPException) as discovery_denied:
        _require_domain("association", discovery_workspace.id, db)
    assert discovery_denied.value.status_code == 403
    assert discovery_denied.value.detail["minimum_plan"] == "basic"

    basic_user, basic_workspace, _ = _workspace(db, "association", plan_code="basic")
    _require_domain("association", basic_workspace.id, db)
    from app.domain_routes import domain_catalog
    result = domain_catalog(basic_user, WorkspaceContext(
        basic_workspace.id, basic_workspace.owner_user_id, "admin", True,
        frozenset(ROLE_PERMISSIONS["admin"])), db)
    assert result["label"] == "Association / tontine"
    assert {item["code"] for item in result["modules"]} == {
        "participant", "contribution", "tontine_cycle", "tontine_period",
        "profit_rule", "profit_distribution"}
    db.close()


def test_association_tontine_fixed_turns_and_per_period_choice(database):
    db = database()
    user, workspace, context = _workspace(db, "association", plan_code="basic")
    names = ["Aminata", "Boubacar", "Chantal"]
    participants = [_create(db, user, context, "participant", name, {
        "display_name": name, "joined_on": "2026-10-01", "status": "active",
    }) for name in names]
    assert len(participants) == 3
    cycle = _create(db, user, context, "tontine_cycle", "Tontine 2026", {
        "cycle_code": "TN-2026", "mode": "fixed_order",
        "contribution_amount": 1000, "frequency": "monthly",
        "starts_on": "2026-11-01", "total_periods": 3,
        "members": names, "beneficiary_order": names,
    })
    assert cycle["data"]["mode"] == "fixed_order"
    for name, amount in (("Aminata", 1000), ("Boubacar", 750)):
        _create(db, user, context, "contribution", f"Cotisation {name}", {
            "participant_name": name, "category": "tontine", "amount": amount,
            "paid_on": "2026-11-05", "cycle_code": "TN-2026", "period_number": 1,
        })

    with pytest.raises(HTTPException) as fixed_order:
        _create(db, user, context, "tontine_period", "Période 1", {
            "cycle_code": "TN-2026", "period_number": 1,
            "recipient_name": "Boubacar", "status": "planned",
        })
    assert fixed_order.value.status_code == 422
    assert fixed_order.value.detail["code"] == "tontine_fixed_order_mismatch"

    first_period = _create(db, user, context, "tontine_period", "Période 1", {
        "cycle_code": "TN-2026", "period_number": 1,
        "recipient_name": "Aminata", "status": "paid", "paid_out_on": "2026-11-06",
    })
    assert first_period["data"]["expected_amount"] == 3000
    assert first_period["data"]["collected_amount"] == 1750
    assert first_period["data"]["payout_amount"] == 1750
    with pytest.raises(HTTPException) as duplicate:
        _create(db, user, context, "tontine_period", "Période 1 bis", {
            "cycle_code": "TN-2026", "period_number": 1,
            "recipient_name": "Aminata", "status": "planned",
        })
    assert duplicate.value.status_code == 409

    flexible_cycle = _create(db, user, context, "tontine_cycle", "Tontine libre", {
        "cycle_code": "TN-LIBRE", "mode": "choose_each_period",
        "contribution_amount": 500, "frequency": "weekly",
        "starts_on": "2026-11-01", "total_periods": 3,
        "members": names,
    })
    assert flexible_cycle["data"]["beneficiary_order"] == []
    selected = _create(db, user, context, "tontine_period", "Période libre 1", {
        "cycle_code": "TN-LIBRE", "period_number": 1,
        "recipient_name": "Chantal", "status": "planned",
    })
    assert selected["data"]["recipient_name"] == "Chantal"
    _create(db, user, context, "contribution", "Versement Chantal", {
        "participant_name": "Chantal", "category": "tontine", "amount": 250,
        "paid_on": "2026-11-07", "cycle_code": "TN-LIBRE", "period_number": 1,
    })
    listed = list_domain_records(user, context, db, record_type="tontine_period",
        include_archived=False, limit=100, offset=0)
    listed_selected = next(row for row in listed if row["id"] == selected["id"])
    assert listed_selected["data"]["collected_amount"] == 250
    db.close()


def test_association_contributions_and_profit_rules_calculate_allocations(database):
    db = database()
    user, workspace, context = _workspace(db, "association", plan_code="basic")
    for name in ("Awa", "Binta", "Clément"):
        _create(db, user, context, "participant", name, {
            "display_name": name, "status": "active",
        })
    _create(db, user, context, "contribution", "Cotisation Awa", {
        "participant_name": "Awa", "category": "regular", "amount": 1000,
        "paid_on": "2026-12-03",
    })
    _create(db, user, context, "contribution", "Cotisation Binta", {
        "participant_name": "Binta", "category": "special", "amount": 3000,
        "paid_on": "2026-12-04",
    })
    summary = domain_summary(user, context, db)
    assert {item["category"]: item["amount"]
            for item in summary["contributions_by_source"]} == {
                "regular": 1000, "special": 3000,
            }
    weighted = _create(db, user, context, "profit_rule", "Selon cotisations", {
        "rule_name": "Selon cotisations", "method": "contribution_weighted",
        "reserve_percentage": "0",
    })
    distribution = _create(db, user, context, "profit_distribution", "Bénéfice décembre", {
        "rule_name": weighted["data"]["rule_name"], "profit_amount": 8000,
        "currency_code": "XOF", "occurred_at": "2026-12-15T12:00:00Z",
        "period_start": "2026-12-01", "period_end": "2026-12-31",
    })
    assert distribution["data"]["distributed_amount"] == 8000
    assert distribution["data"]["allocations"] == [
        {"participant_name": "Awa", "percentage": "25.00", "amount": 2000},
        {"participant_name": "Binta", "percentage": "75.00", "amount": 6000},
    ]

    equal = _create(db, user, context, "profit_rule", "Parts égales", {
        "rule_name": "Parts égales", "method": "equal", "reserve_percentage": "10",
    })
    equal_distribution = _create(db, user, context, "profit_distribution", "Bénéfice partagé également", {
        "rule_name": equal["data"]["rule_name"], "profit_amount": 10000,
        "currency_code": "XOF", "occurred_at": "2026-12-16T12:00:00Z",
    })
    assert equal_distribution["data"]["reserve_amount"] == 1000
    assert [row["amount"] for row in equal_distribution["data"]["allocations"]] == [3000, 3000, 3000]

    custom = _create(db, user, context, "profit_rule", "Parts personnalisées", {
        "rule_name": "Parts personnalisées", "method": "custom_percentages",
        "reserve_percentage": "10",
        "custom_shares": [
            {"participant_name": "Awa", "percentage": "50"},
            {"participant_name": "Binta", "percentage": "30"},
            {"participant_name": "Clément", "percentage": "20"},
        ],
    })
    allocated = _create(db, user, context, "profit_distribution", "Bénéfice exceptionnel", {
        "rule_name": custom["data"]["rule_name"], "profit_amount": 10001,
        "currency_code": "XOF", "occurred_at": "2026-12-20T12:00:00Z",
    })
    assert allocated["data"]["reserve_amount"] == 1000
    assert allocated["data"]["distributed_amount"] == 9001
    assert sum(row["amount"] for row in allocated["data"]["allocations"]) == 9001
    assert [row["amount"] for row in allocated["data"]["allocations"]] == [4500, 2700, 1801]
    assert allocated["data"]["allocations"][-1]["participant_name"] == "Clément"

    with pytest.raises(HTTPException) as invalid_rule:
        _create(db, user, context, "profit_rule", "Parts invalides", {
            "rule_name": "Parts invalides", "method": "custom_percentages",
            "custom_shares": [{"participant_name": "Awa", "percentage": "75"}],
        })
    assert invalid_rule.value.status_code == 422
    db.close()


def test_delivery_domain_is_available_on_basic_and_validates_delivery_records(database):
    db = database()
    user, workspace, context = _workspace(db, "delivery", plan_code="basic")
    _require_domain("delivery", workspace.id, db)
    from app.domain_routes import domain_catalog
    catalog = domain_catalog(user, context, db)
    assert catalog["label"] == "Livraison"
    assert {item["code"] for item in catalog["modules"]} == {"delivery_order"}

    delivery = _create(db, user, context, "delivery_order", "Course DLV-001", {
        "customer_name": "Aminata Traoré",
        "customer_phone": "+22670000001",
        "pickup_address": "Marché central, entrée nord",
        "delivery_address": "Secteur 15, rue 42",
        "package_description": "Deux sacs de riz",
        "delivery_fee": 1500,
        "currency_code": "XOF",
    })
    assert delivery["data"]["status"] == "pending"
    assert delivery["data"]["delivery_fee"] == 1500

    with pytest.raises(HTTPException) as negative_fee:
        _create(db, user, context, "delivery_order", "Course invalide", {
            "customer_name": "Aminata Traoré",
            "customer_phone": "+22670000001",
            "pickup_address": "Marché central",
            "delivery_address": "Secteur 15",
            "package_description": "Un colis",
            "delivery_fee": -1,
        })
    assert negative_fee.value.status_code == 422
    db.close()
