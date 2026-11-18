import json
import re
import uuid
from pathlib import Path

import pytest
from fastapi import HTTPException

import app.admin as admin_routes
from app.models import Profile, Role, SubscriptionPlan
from app.plans import (DEFAULT_PLANS, FEATURE_REGISTRY, feature_catalog,
                       plan_catalog, plan_from_snapshot, require_feature,
                       unavailable_plan_features)
from app.schemas import PlanCreate, PlanUpsert


def test_default_plans_do_not_enable_unavailable_features():
    for plan in DEFAULT_PLANS.values():
        assert unavailable_plan_features(plan.features) == []


def test_vigie_text_stays_commercially_available_while_dictation_is_partial():
    assert FEATURE_REGISTRY["vigie_text"]["technical_status"] == "available"
    assert FEATURE_REGISTRY["voice_input"]["technical_status"] == "partial"
    assert all(plan.features["vigie_text"] for plan in DEFAULT_PLANS.values())
    assert all(not plan.features["voice_input"] for plan in DEFAULT_PLANS.values())


def test_pending_plan_migration_disables_every_partial_or_unimplemented_entitlement():
    migration = (Path(__file__).resolve().parents[2] / "supabase" / "migrations" /
        "20261117120000_hide_unimplemented_plan_features.sql").read_text(encoding="utf-8")
    unavailable = {
        "discovery": {"offline", "weekly_chart", "voice_input"},
        "basic": {"offline", "weekly_chart", "voice_input", "rankings", "image_export"},
        "standard": {"offline", "weekly_chart", "voice_input", "rankings", "image_export",
            "workspace_restaurant", "workspace_hospitality", "workspace_import_export",
            "alerts", "full_debts", "csv_export", "analytics"},
        "complete": {"offline", "weekly_chart", "voice_input", "rankings", "image_export",
            "workspace_restaurant", "workspace_hospitality", "workspace_import_export",
            "alerts", "full_debts", "csv_export", "analytics", "assistant_advanced",
            "forecasts", "anomalies"},
    }
    payloads = {
        match.group(2): json.loads(match.group(1))
        for match in re.finditer(
            r"\|\|\s*'(\{.*?\})'::jsonb\)::json\s+WHERE\s+code\s*=\s*'([^']+)';",
            migration, flags=re.IGNORECASE | re.DOTALL)
    }
    for code, feature_ids in unavailable.items():
        assert payloads[code] == {feature_id: False for feature_id in feature_ids}


def test_feature_catalog_does_not_advertise_unavailable_plan_access(database):
    db = database()
    catalog = {feature["id"]: feature for feature in feature_catalog(db)}
    for feature_id, definition in FEATURE_REGISTRY.items():
        if definition["technical_status"] != "available":
            assert all(value is False for value in catalog[feature_id]["plan_access"].values())
    db.close()


@pytest.mark.parametrize("feature_id", [
    "weekly_chart", "offline", "workspace_restaurant", "workspace_hospitality",
    "workspace_import_export", "voice_input",
])
def test_backend_refuses_unavailable_features_even_if_entitled(database, feature_id):
    user = Profile(id=uuid.uuid4(), phone_number="+22670000001", full_name="Test")
    db = database()
    db.add(user)
    db.commit()

    with pytest.raises(HTTPException) as denied:
        require_feature(user, db, feature_id)
    assert denied.value.status_code == 403
    assert denied.value.detail["code"] == "feature_not_available"
    db.close()


@pytest.mark.parametrize("feature_id", [
    "weekly_chart", "offline", "workspace_restaurant", "workspace_hospitality",
    "workspace_import_export", "voice_input",
])
def test_super_admin_cannot_sell_an_unavailable_feature(database, feature_id):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Owner")
    db = database()
    db.add(owner)
    db.commit()
    payload = PlanUpsert(
        label="Basique", monthly_price=3000, max_products=25,
        max_operations_month=150, max_open_credits=15, history_days=3650,
        voice_minutes=60, max_members=2,
        owner_counts_toward_member_limit=True,
        features={**DEFAULT_PLANS["basic"].features, feature_id: True},
    )

    with pytest.raises(HTTPException) as denied:
        admin_routes.update_plan("basic", payload, owner, db)
    assert denied.value.status_code == 422
    assert denied.value.detail["code"] == "feature_not_available"
    assert denied.value.detail["features"] == [feature_id]
    db.close()


@pytest.mark.parametrize("feature_id", [
    "weekly_chart", "offline", "workspace_restaurant", "workspace_hospitality",
    "workspace_import_export", "voice_input",
])
def test_super_admin_cannot_create_plan_with_unavailable_feature(database, feature_id):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Owner")
    db = database()
    db.add(owner)
    db.commit()
    payload = PlanCreate(
        code="future_plan", label="Nouvelle formule", monthly_price=4000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60,
        features={feature_id: True},
    )

    with pytest.raises(HTTPException) as denied:
        admin_routes.create_plan(payload, owner, db)
    assert denied.value.status_code == 422
    assert denied.value.detail["code"] == "feature_not_available"
    assert denied.value.detail["features"] == [feature_id]
    db.close()


def test_legacy_plan_rows_and_purchase_snapshots_do_not_expose_partial_features(database):
    db = database()
    values = dict(DEFAULT_PLANS["basic"].__dict__)
    values.pop("archived")
    values["features"] = {"multi_workspace": True, "offline": True}
    db.add(SubscriptionPlan(**values, active=True))
    db.commit()

    persisted = {plan["code"]: plan for plan in plan_catalog(db)}["basic"]
    snapshot = plan_from_snapshot({**DEFAULT_PLANS["basic"].__dict__,
                                   "features": {"multi_workspace": True, "offline": True}})

    assert persisted["features"]["offline"] is False
    assert snapshot.features["offline"] is False
    assert persisted["features"]["multi_workspace"] is True
    assert snapshot.features["multi_workspace"] is True
    assert persisted["features"]["vigie_text"] is True
    assert snapshot.features["vigie_text"] is True
    db.close()
