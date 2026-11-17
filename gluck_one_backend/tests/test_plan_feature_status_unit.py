import uuid

import pytest
from fastapi import HTTPException

import app.admin as admin_routes
from app.models import Profile, Role
from app.plans import (DEFAULT_PLANS, FEATURE_REGISTRY, feature_catalog,
                       require_feature, unavailable_plan_features)
from app.schemas import PlanCreate, PlanUpsert


def test_default_plans_do_not_enable_unimplemented_features():
    for plan in DEFAULT_PLANS.values():
        assert unavailable_plan_features(plan.features) == []


def test_feature_catalog_does_not_advertise_unimplemented_plan_access(database):
    db = database()
    catalog = {feature["id"]: feature for feature in feature_catalog(db)}
    for feature_id, definition in FEATURE_REGISTRY.items():
        if definition["technical_status"] == "not_implemented":
            assert all(value is False for value in catalog[feature_id]["plan_access"].values())
    db.close()


def test_backend_refuses_a_not_implemented_feature_even_if_entitled(database):
    user = Profile(id=uuid.uuid4(), phone_number="+22670000001", full_name="Test")
    db = database()
    db.add(user)
    db.commit()

    with pytest.raises(HTTPException) as denied:
        require_feature(user, db, "weekly_chart")
    assert denied.value.status_code == 403
    assert denied.value.detail["code"] == "feature_not_available"
    db.close()


def test_super_admin_cannot_sell_a_not_implemented_feature(database):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Owner")
    db = database()
    db.add(owner)
    db.commit()
    payload = PlanUpsert(
        label="Basique", monthly_price=3000, max_products=25,
        max_operations_month=150, max_open_credits=15, history_days=3650,
        voice_minutes=60, max_members=2,
        owner_counts_toward_member_limit=True,
        features={**DEFAULT_PLANS["basic"].features, "weekly_chart": True},
    )

    with pytest.raises(HTTPException) as denied:
        admin_routes.update_plan("basic", payload, owner, db)
    assert denied.value.status_code == 422
    assert denied.value.detail["code"] == "feature_not_available"
    assert denied.value.detail["features"] == ["weekly_chart"]
    db.close()


def test_super_admin_cannot_create_plan_with_not_implemented_feature(database):
    owner = Profile(id=uuid.uuid4(), role=Role.super_admin, full_name="Owner")
    db = database()
    db.add(owner)
    db.commit()
    payload = PlanCreate(
        code="future_plan", label="Nouvelle formule", monthly_price=4000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60,
        features={"weekly_chart": True},
    )

    with pytest.raises(HTTPException) as denied:
        admin_routes.create_plan(payload, owner, db)
    assert denied.value.status_code == 422
    assert denied.value.detail["code"] == "feature_not_available"
    assert denied.value.detail["features"] == ["weekly_chart"]
    db.close()
