import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import select

from app.auth import current_profile
from app.models import (AdminAuditLog, PaymentStatus, Profile, Role, Subscription,
                        SubscriptionPayment, SubscriptionStatus)
from app.plans import Plan, effective_price, price_for_duration


def _customer(client, database):
    admin = client.current_user
    admin.role = Role.super_admin
    customer = Profile(id=uuid.uuid4(), phone_number="+22670000002", full_name="Abonné test")
    db = database()
    stored_admin = db.get(Profile, admin.id)
    assert stored_admin is not None
    stored_admin.role = Role.super_admin
    db.add(customer)
    db.commit()
    db.close()
    client.app.dependency_overrides[current_profile] = lambda: customer
    return admin, customer


def test_public_catalog_matches_presentation_prices_and_quotas(client):
    response = client.get("/api/v1/subscription/plans")
    assert response.status_code == 200
    plans = {row["code"]: row for row in response.json()["plans"]}
    expected = {
        "discovery": (0, 5, 15, 5, 3),
        "basic": (3000, 25, 150, 15, 3650),
        "standard": (7500, 60, 500, 25, 3650),
        "complete": (15000, 150, 1500, 50, 3650),
    }
    for code, values in expected.items():
        row = plans[code]
        assert (row["monthly_price"], row["max_products"], row["max_operations_month"],
                row["max_open_credits"], row["history_days"]) == values
        assert "voice_minutes" not in row
    assert {code: plans[code]["max_members"] for code in plans} == {
        "discovery": None, "basic": 2, "standard": 5, "complete": 10,
    }
    assert all(plans[code]["owner_counts_toward_member_limit"] is True
               for code in ("basic", "standard", "complete"))
    delivery = next(row for row in response.json()["features"]
                    if row["id"] == "workspace_delivery")
    assert delivery["minimum_plan"] == "basic"
    assert delivery["technical_status"] == "available"
    assert delivery["plan_access"] == {
        "discovery": False, "basic": True, "standard": True, "complete": True,
    }


def test_public_feature_catalog_reports_pdf_export_as_available(client):
    response = client.get("/api/v1/subscription/plans")
    assert response.status_code == 200
    features = {row["id"]: row for row in response.json()["features"]}

    assert features["basic_pdf"]["technical_status"] == "available"
    assert "PDF" in features["basic_pdf"]["status_message"]
    assert features["detailed_pdf"]["technical_status"] == "available"
    assert "période" in features["detailed_pdf"]["status_message"]
    assert features["vigie_text"]["technical_status"] == "available"
    assert "confirmée" in features["vigie_text"]["status_message"]
    assert features["voice_input"]["technical_status"] == "partial"
    assert "bêta" in features["voice_input"]["status_message"]
    assert features["csv_export"]["technical_status"] == "not_implemented"


def test_public_feature_catalog_describes_cross_device_sync_limits(client):
    response = client.get("/api/v1/subscription/plans")
    assert response.status_code == 200
    features = {row["id"]: row for row in response.json()["features"]}
    offline = features["offline"]

    assert offline["technical_status"] == "partial"
    assert "nouvel appareil" in offline["status_message"]
    assert "limite d’historique du forfait" in offline["status_message"]
    assert "écran de résolution" in offline["status_message"]


def test_subscription_does_not_advertise_unmeasured_voice_minutes(client):
    state = client.get("/api/v1/subscription/me")
    assert state.status_code == 200
    body = state.json()
    assert "vigie_text" in body["available_features"]
    assert "voice_input" not in body["available_features"]
    assert "voice_minutes" not in body["plan"]
    assert "voice_minutes" not in body["quota_usage"]


def test_monthly_plan_annual_price_is_ten_months():
    from app.plans import DEFAULT_PLANS

    plan = DEFAULT_PLANS["basic"]
    assert price_for_duration(plan, 1) == 3000
    assert price_for_duration(plan, 12) == 30000
    assert price_for_duration(plan, 24) == 60000
    annual_only = Plan(**{**plan.__dict__, "billing_period": "annual", "period_months": 12})
    assert price_for_duration(annual_only, 12) == 30000
    assert price_for_duration(annual_only, 24) == 60000
    promotional = Plan(**{**annual_only.__dict__, "promo_price": 2000})
    assert price_for_duration(promotional, 12) == 20000
    assert price_for_duration(
        Plan(**{**plan.__dict__, "monthly_price": 3001}), 12) == 30010


def test_customer_can_request_manual_subscription_payment_and_admin_approves_with_audit(
        client, database):
    admin, customer = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 2, "amount": 6000,
        "payment_method": "orange_money", "reference": "MOBILE-TXN-2026-01",
    })
    assert request.status_code == 201
    assert request.json()["status"] == "pending"
    client.app.dependency_overrides[current_profile] = lambda: admin
    approved = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Référence et montant vérifiés",
    })
    assert approved.status_code == 200
    assert approved.json()["status"] == "verified"
    replay = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Double validation interdite",
    })
    assert replay.status_code == 409
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "MOBILE-TXN-2026-01"))
    sub = db.scalar(select(Subscription).where(Subscription.user_id == customer.id))
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "subscription.payment_approved"))
    assert payment is not None and payment.status is PaymentStatus.verified
    assert sub is not None and sub.plan_code == "basic" and sub.grace_days == 7
    assert payment.subscription_id == sub.id
    assert audit is not None and audit.actor_id == admin.id
    db.close()


def test_customer_payment_request_checks_price_reference_and_active_plan_policy(client, database):
    _, customer = _customer(client, database)
    wrong_amount = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 1, "amount": 2999,
        "payment_method": "wave", "reference": "TXN-WRONG-AMOUNT",
    })
    assert wrong_amount.status_code == 422
    payload = {"plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "wave", "reference": "TXN-UNIQUE-REF"}
    assert client.post("/api/v1/subscription/payment-requests", json=payload).status_code == 201
    duplicate = client.post("/api/v1/subscription/payment-requests", json=payload)
    assert duplicate.status_code == 409
    db = database()
    db.add(Subscription(user_id=customer.id, plan_code="basic", status=SubscriptionStatus.active,
        started_at=datetime.now(timezone.utc),
        expires_at=datetime.now(timezone.utc) + timedelta(days=25), grace_days=7))
    db.commit()
    db.close()
    switch = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "standard", "months": 1, "amount": 7500,
        "payment_method": "wave", "reference": "TXN-PLAN-SWITCH"})
    assert switch.status_code == 409
    assert switch.json()["detail"]["code"] == "plan_change_policy_unconfigured"


def test_admin_rejects_manual_payment_and_records_audit(client, database):
    admin, _ = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "standard", "months": 1, "amount": 7500,
        "payment_method": "moov_money", "reference": "TXN-REJECT-001"})
    assert request.status_code == 201
    client.app.dependency_overrides[current_profile] = lambda: admin
    response = client.post(f"/api/v1/admin/payments/{request.json()['id']}/reject", json={
        "justification": "Preuve de paiement non reçue"})
    assert response.status_code == 200
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "TXN-REJECT-001"))
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "subscription.payment_rejected"))
    assert payment is not None and payment.status is PaymentStatus.rejected
    assert audit is not None and audit.actor_id == admin.id
    assert db.scalar(select(Subscription).where(Subscription.user_id == payment.user_id)) is None
    db.close()


def test_admin_cannot_manually_approve_provider_payment(client, database):
    admin, customer = _customer(client, database)
    db = database()
    payment = SubscriptionPayment(user_id=customer.id, amount=3000,
        payment_method="yengapay", reference="YENGA-PROVIDER-ONLY",
        plan_code="basic", months=1, status=PaymentStatus.pending)
    db.add(payment)
    db.commit()
    payment_id = payment.id
    db.close()
    client.app.dependency_overrides[current_profile] = lambda: admin
    response = client.post(f"/api/v1/admin/payments/{payment_id}/approve", json={
        "justification": "Le fournisseur doit vérifier cette transaction"})
    assert response.status_code == 409
    db = database()
    stored = db.get(SubscriptionPayment, payment_id)
    assert stored is not None and stored.status is PaymentStatus.pending
    assert db.scalar(select(Subscription).where(Subscription.user_id == customer.id)) is None
    db.close()


def test_admin_approval_rechecks_amount_and_current_plan_availability(client, database):
    admin, customer = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "orange_money", "reference": "TXN-APPROVAL-RECHECK"})
    assert request.status_code == 201
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "TXN-APPROVAL-RECHECK"))
    assert payment is not None
    payment.amount = 2999
    db.commit()
    db.close()
    client.app.dependency_overrides[current_profile] = lambda: admin
    response = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Le montant stocké doit correspondre au tarif de la formule"})
    assert response.status_code == 409
    assert response.json()["detail"]["code"] == "payment_amount_mismatch"


def test_custom_plan_is_public_and_archival_preserves_active_entitlements(client, database):
    admin, customer = _customer(client, database)
    client.app.dependency_overrides[current_profile] = lambda: admin
    payload = {
        "code": "starter_plus", "label": "Starter Plus", "description": "Offre personnalisée",
        "monthly_price": 1800, "billing_period": "monthly", "period_months": 1,
        "sort_order": 20, "promo_price": 1500,
        "max_products": 0, "max_operations_month": 0, "max_open_credits": 0,
        "history_days": 90, "voice_minutes": 0,
        "features": {"daily_summary": True}, "active": True, "archived": False,
    }
    created = client.post("/api/v1/admin/plans", json=payload)
    assert created.status_code == 201, created.text
    assert created.json()["code"] == "starter_plus"
    client.app.dependency_overrides[current_profile] = lambda: customer
    catalog = client.get("/api/v1/subscription/plans")
    assert any(plan["code"] == "starter_plus" for plan in catalog.json()["plans"])

    client.app.dependency_overrides[current_profile] = lambda: admin
    activated = client.post("/api/v1/admin/subscriptions/activate", json={
        "user_id": str(customer.id), "plan_code": "starter_plus", "months": 1,
        "payment_amount": 1500, "payment_method": "manual",
        "reference": "CUSTOM-PLAN-ACTIVATION", "justification": "Montant vérifié",
    })
    assert activated.status_code == 200, activated.text
    archived = client.put("/api/v1/admin/plans/starter_plus", json={
        **payload, "archived": True,
    })
    assert archived.status_code == 200, archived.text
    client.app.dependency_overrides[current_profile] = lambda: customer
    catalog = client.get("/api/v1/subscription/plans")
    assert all(plan["code"] != "starter_plus" for plan in catalog.json()["plans"])
    state = client.get("/api/v1/subscription/me")
    assert state.status_code == 200
    assert state.json()["plan"]["code"] == "starter_plus"
    assert state.json()["plan"]["max_products"] == 0
    assert state.json()["quota_usage"]["products"]["status"] == "unlimited"
    db = database()
    audit = db.scalar(select(AdminAuditLog).where(AdminAuditLog.action == "plan.updated"))
    assert audit is not None and audit.old_value and audit.new_value
    assert audit.old_value["active"] is True and audit.new_value["archived"] is True
    db.close()


def test_pending_payment_keeps_quoted_price_and_rights_after_plan_change(client, database):
    admin, customer = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "orange_money", "reference": "PRICE-SNAPSHOT-001",
    })
    assert request.status_code == 201
    client.app.dependency_overrides[current_profile] = lambda: admin
    updated = client.put("/api/v1/admin/plans/basic", json={
        "label": "Basique", "description": "Tarif mis à jour", "monthly_price": 4200,
        "billing_period": "monthly", "period_months": 1, "sort_order": 10,
        "promo_price": None, "promo_starts_at": None, "promo_ends_at": None,
        "max_products": 3, "max_operations_month": 10, "max_open_credits": 2,
        "history_days": 3650, "voice_minutes": 60,
        "features": {"daily_summary": False}, "active": True, "archived": False,
    })
    assert updated.status_code == 200, updated.text
    approved = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Rapprochement effectué avec le tarif à la date de demande",
    })
    assert approved.status_code == 200, approved.text
    db = database()
    subscription = db.scalar(select(Subscription).where(Subscription.user_id == customer.id))
    assert subscription is not None
    assert subscription.plan_snapshot["monthly_price"] == 3000
    assert subscription.plan_snapshot["max_products"] == 25
    assert subscription.plan_snapshot["features"]["daily_summary"] is True
    db.close()


def test_annual_only_plan_uses_ten_monthly_base_prices(client, database):
    admin, customer = _customer(client, database)
    client.app.dependency_overrides[current_profile] = lambda: admin
    created = client.post("/api/v1/admin/plans", json={
        "code": "annual_shop", "label": "Annuel", "description": "Paiement annuel",
        "monthly_price": 3000, "billing_period": "annual", "period_months": 12,
        "sort_order": 5, "promo_price": 2000,
        "max_products": 0, "max_operations_month": 0, "max_open_credits": 0,
        "history_days": 3650, "voice_minutes": 0, "features": {"daily_summary": True},
        "active": True,
    })
    assert created.status_code == 201, created.text
    client.app.dependency_overrides[current_profile] = lambda: customer
    partial = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "annual_shop", "months": 6, "amount": 10000,
        "payment_method": "wave", "reference": "ANNUAL-PARTIAL",
    })
    assert partial.status_code == 422
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "annual_shop", "months": 12, "amount": 20000,
        "payment_method": "wave", "reference": "ANNUAL-PROMO-001",
    })
    assert request.status_code == 201, request.text
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "ANNUAL-PROMO-001"))
    assert payment is not None
    assert payment.unit_price == 20000 and payment.plan_snapshot["monthly_price"] == 3000
    assert payment.plan_snapshot["period_months"] == 12
    db.close()


def test_monthly_plan_accepts_discounted_annual_request_and_admin_approval(client, database):
    admin, customer = _customer(client, database)
    undiscounted = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 12, "amount": 36000,
        "payment_method": "orange_money", "reference": "ANNUAL-FULL-PRICE",
    })
    assert undiscounted.status_code == 422
    assert undiscounted.json()["detail"]["code"] == "payment_amount_mismatch"

    requested = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 12, "amount": 30000,
        "payment_method": "orange_money", "reference": "ANNUAL-DISCOUNTED-001",
    })
    assert requested.status_code == 201, requested.text
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "ANNUAL-DISCOUNTED-001"))
    assert payment is not None
    assert payment.amount == 30000 and payment.months == 12
    db.close()

    client.app.dependency_overrides[current_profile] = lambda: admin
    approved = client.post(f"/api/v1/admin/payments/{requested.json()['id']}/approve", json={
        "justification": "Paiement annuel confirmé au tarif réduit",
    })
    assert approved.status_code == 200, approved.text
    db = database()
    subscription = db.scalar(select(Subscription).where(
        Subscription.user_id == customer.id))
    assert subscription is not None and subscription.plan_code == "basic"
    assert subscription.expires_at - subscription.started_at > timedelta(days=360)
    db.close()


def test_existing_subscription_keeps_entitlements_after_plan_edit_and_archive(client, database):
    admin, customer = _customer(client, database)
    client.app.dependency_overrides[current_profile] = lambda: admin
    payload = {
        "code": "stable_terms", "label": "Droits stables", "monthly_price": 1000,
        "max_products": 8, "max_operations_month": 20, "max_open_credits": 4,
        "history_days": 90, "voice_minutes": 0, "features": {"daily_summary": True},
        "max_members": 3, "owner_counts_toward_member_limit": True,
        "active": True,
    }
    assert client.post("/api/v1/admin/plans", json=payload).status_code == 201
    assert client.post("/api/v1/admin/subscriptions/activate", json={
        "user_id": str(customer.id), "plan_code": "stable_terms", "months": 1,
        "payment_amount": 1000, "payment_method": "manual",
        "reference": "STABLE-TERMS-001", "justification": "Test de conservation des droits",
    }).status_code == 200
    db = database()
    subscription = db.scalar(select(Subscription).where(
        Subscription.user_id == customer.id))
    assert subscription is not None
    subscription.expires_at = datetime.now(timezone.utc) - timedelta(days=1)
    subscription.grace_days = 7
    db.commit()
    db.close()
    edited = client.put("/api/v1/admin/plans/stable_terms", json={
        **payload, "label": "Droits réduits", "monthly_price": 2000,
        "max_products": 1, "max_members": 1, "features": {"daily_summary": False},
    })
    assert edited.status_code == 200
    client.app.dependency_overrides[current_profile] = lambda: customer
    state = client.get("/api/v1/subscription/me").json()
    assert state["plan"]["monthly_price"] == 1000
    assert state["plan"]["max_products"] == 8
    assert state["plan"]["max_members"] == 3
    assert next(feature for feature in state["feature_access"]
        if feature["id"] == "daily_summary")["plan_entitled"] is True
    for index in range(8):
        response = client.post("/api/v1/products", json={
            "name": f"Ancien droit {index}", "unit": "unité", "purchase_price": 0,
            "retail_price": 1, "stock_quantity": 0,
        })
        assert response.status_code == 201
    denied = client.post("/api/v1/products", json={
        "name": "Neuvième", "unit": "unité", "purchase_price": 0,
        "retail_price": 1, "stock_quantity": 0,
    })
    assert denied.status_code == 403
    assert denied.json()["detail"]["code"] == "plan_limit_reached"
    db = database()
    subscription = db.scalar(select(Subscription).where(Subscription.user_id == customer.id))
    assert subscription is not None and subscription.plan_snapshot["max_products"] == 8
    db.close()


def test_zero_quotas_are_unlimited_but_finite_operation_quota_is_enforced(client, database):
    admin, customer = _customer(client, database)
    client.app.dependency_overrides[current_profile] = lambda: admin
    payload = {
        "code": "quota_zero", "label": "Quota vérifié", "monthly_price": 500,
        "max_products": 0, "max_operations_month": 1, "max_open_credits": 0,
        "history_days": 30, "voice_minutes": 0, "features": {"daily_summary": True},
        "active": True,
    }
    assert client.post("/api/v1/admin/plans", json=payload).status_code == 201
    assert client.post("/api/v1/admin/subscriptions/activate", json={
        "user_id": str(customer.id), "plan_code": "quota_zero", "months": 1,
        "payment_amount": 500, "payment_method": "manual",
        "reference": "ZERO-QUOTA-001", "justification": "Test de quotas serveur",
    }).status_code == 200
    client.app.dependency_overrides[current_profile] = lambda: customer
    for index in range(7):
        assert client.post("/api/v1/products", json={
            "name": f"Sans limite {index}", "unit": "unité", "purchase_price": 0,
            "retail_price": 1, "stock_quantity": 0,
        }).status_code == 201
    assert client.post("/api/v1/expenses", json={
        "operation_id": str(uuid.uuid4()), "label": "Première dépense", "amount": 1,
        "occurred_at": (datetime.now(timezone.utc) - timedelta(days=60)).isoformat(),
    }).status_code == 201
    denied = client.post("/api/v1/expenses", json={
        "operation_id": str(uuid.uuid4()), "label": "Deuxième dépense", "amount": 1,
        "occurred_at": (datetime.now(timezone.utc) - timedelta(days=60)).isoformat(),
    })
    assert denied.status_code == 403
    assert denied.json()["detail"]["code"] == "plan_limit_reached"


def test_promotion_start_is_inclusive_and_end_is_exclusive():
    start = datetime(2026, 11, 3, 10, tzinfo=timezone.utc)
    end = datetime(2026, 11, 4, 10, tzinfo=timezone.utc)
    plan = Plan("promo", "Promotion", 3000, 1, 1, 1, 1, 0, {},
        promo_price=2000, promo_starts_at=start, promo_ends_at=end)
    assert effective_price(plan, start - timedelta(microseconds=1)) == 3000
    assert effective_price(plan, start) == 2000
    assert effective_price(plan, end - timedelta(microseconds=1)) == 2000
    assert effective_price(plan, end) == 3000


def test_archived_but_active_database_row_cannot_be_offered_or_purchased(client, database):
    admin, _ = _customer(client, database)
    db = database()
    from app.models import SubscriptionPlan
    db.add(SubscriptionPlan(code="inconsistent_archive", label="Archivé", monthly_price=1000,
        max_products=1, max_operations_month=1, max_open_credits=1, history_days=1,
        voice_minutes=0, features={}, active=True,
        archived_at=datetime.now(timezone.utc)))
    db.commit()
    db.close()
    client.app.dependency_overrides[current_profile] = lambda: admin
    catalog = client.get("/api/v1/subscription/plans").json()["plans"]
    assert all(plan["code"] != "inconsistent_archive" for plan in catalog)
    response = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "inconsistent_archive", "months": 1, "amount": 1000,
        "payment_method": "wave", "reference": "ARCHIVED-PLAN-001",
    })
    assert response.status_code == 404


def test_admin_cannot_approve_unsnapshotted_quote_for_inconsistent_archived_plan(client, database):
    admin, customer = _customer(client, database)
    request = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "wave", "reference": "ARCHIVED-QUOTE-002",
    })
    assert request.status_code == 201
    db = database()
    from app.models import SubscriptionPlan
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "ARCHIVED-QUOTE-002"))
    assert payment is not None
    payment.plan_snapshot = None  # Legacy quote from before purchase snapshots existed.
    plan = SubscriptionPlan(code="basic", label="Basique", monthly_price=3000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60, features={}, active=True)
    plan.archived_at = datetime.now(timezone.utc)
    plan.active = True  # Inconsistent persisted state must fail closed.
    db.add(plan)
    db.commit()
    db.close()

    client.app.dependency_overrides[current_profile] = lambda: admin
    approved = client.post(f"/api/v1/admin/payments/{request.json()['id']}/approve", json={
        "justification": "Un snapshot absent ne doit pas autoriser l’ancienne formule",
    })
    assert approved.status_code == 409
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "ARCHIVED-QUOTE-002"))
    assert payment is not None and payment.status is PaymentStatus.pending
    assert db.scalar(select(Subscription).where(Subscription.user_id == customer.id)) is None
    db.close()


def test_yengapay_checkout_cannot_bypass_active_plan_change_policy(client, database, monkeypatch):
    _, customer = _customer(client, database)
    db = database()
    now = datetime.now(timezone.utc)
    db.add(Subscription(user_id=customer.id, plan_code="basic",
        status=SubscriptionStatus.active, started_at=now,
        expires_at=now + timedelta(days=30), grace_days=7))
    db.commit()
    db.close()
    called = False

    async def fake_checkout(*_args):
        nonlocal called
        called = True
        raise AssertionError("Le fournisseur ne doit pas être appelé")

    import app.payment_routes as payment_routes
    monkeypatch.setattr(payment_routes, "create_payment_intent", fake_checkout)
    response = client.post("/api/v1/subscription/payment-intents", json={
        "plan_code": "standard", "months": 1,
    })
    assert response.status_code == 409
    assert response.json()["detail"]["code"] == "plan_change_policy_unconfigured"
    assert called is False

def test_super_admin_configures_manual_methods_and_public_endpoint_returns_enabled_only(
        client, database):
    admin, customer = _customer(client, database)
    client.app.dependency_overrides[current_profile] = lambda: admin
    methods = {
        "orange_money": {"enabled": True, "number": "+22670000001",
            "holder_name": "CIME STAGING", "instructions": "Add the CIME payment reference.",
            "account_reference": "Test account"},
        "moov_money": {"enabled": False, "number": "", "holder_name": "",
            "instructions": "", "account_reference": None},
        "telecel_money": {"enabled": False, "number": "", "holder_name": "",
            "instructions": "", "account_reference": None},
        "wave": {"enabled": False, "number": "", "holder_name": "",
            "instructions": "", "account_reference": None},
    }
    saved = client.put("/api/v1/admin/manual-payment-methods", json={
        "methods": methods, "checkout_enabled": True,
        "justification": "Configure hosted mobile money checkout",
    })
    assert saved.status_code == 200
    assert saved.json()["checkout_enabled"] is True
    client.app.dependency_overrides[current_profile] = lambda: customer
    public = client.get("/api/v1/subscription/payment-methods")
    assert public.status_code == 200
    assert public.json()["methods"] == [{
        "code": "orange_money", "name": "Orange Money", **methods["orange_money"],
    }]
    disabled = client.post("/api/v1/subscription/payment-requests", json={
        "plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "wave", "reference": "DISABLED-METHOD-TEST",
    })
    assert disabled.status_code == 409
    assert disabled.json()["detail"]["code"] == "manual_payment_method_disabled"
    db = database()
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "payment.manual_methods.updated"))
    assert audit is not None and audit.actor_id == admin.id
    db.close()


def test_hosted_manual_checkout_can_be_armed_before_methods_are_configured(
        client, database):
    admin, customer = _customer(client, database)
    client.app.dependency_overrides[current_profile] = lambda: admin
    methods = {key: {"enabled": False} for key in (
        "orange_money", "moov_money", "telecel_money", "wave")}
    saved = client.put("/api/v1/admin/manual-payment-methods", json={
        "methods": methods, "checkout_enabled": True,
        "justification": "Prepare manual checkout before adding wallet details",
    })
    assert saved.status_code == 200
    assert saved.json()["checkout_enabled"] is True
    client.app.dependency_overrides[current_profile] = lambda: customer
    intent = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 1})
    assert intent.status_code == 503
    assert intent.json()["detail"]["code"] == "manual_checkout_unconfigured"


def test_hosted_mobile_money_declaration_stays_pending_and_blocks_duplicate_reference(
        client, database):
    admin, customer = _customer(client, database)
    client.app.dependency_overrides[current_profile] = lambda: admin
    methods = {
        "orange_money": {"enabled": True, "number": "+22670000001",
            "holder_name": "CIME STAGING", "instructions": "Transfer the exact amount.",
            "account_reference": None},
        "moov_money": {"enabled": False, "number": "", "holder_name": "",
            "instructions": "", "account_reference": None},
        "telecel_money": {"enabled": False, "number": "", "holder_name": "",
            "instructions": "", "account_reference": None},
        "wave": {"enabled": False, "number": "", "holder_name": "",
            "instructions": "", "account_reference": None},
    }
    saved = client.put("/api/v1/admin/manual-payment-methods", json={
        "methods": methods, "checkout_enabled": True,
        "justification": "Enable isolated hosted checkout test",
    })
    assert saved.status_code == 200
    client.app.dependency_overrides[current_profile] = lambda: customer
    intent = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 1})
    assert intent.status_code == 200
    assert intent.json()["provider"] == "cime_manual"
    page = client.get(intent.json()["checkout_url"])
    assert page.status_code == 200
    assert "Orange Money" in page.text and "+22670000001" in page.text
    assert "3 000 FCFA" in page.text
    declaration = client.post(
        f"/api/v1/subscription/payments/{intent.json()['reference']}/manual-declaration",
        data={"payment_method": "orange_money", "transaction_reference": "ORANGE-TEST-REF-1"})
    assert declaration.status_code == 200
    assert "vérifie le dépôt" in declaration.text
    verify = client.post(
        f"/api/v1/subscription/payments/{intent.json()['reference']}/verify")
    assert verify.status_code == 200
    assert verify.json() == {"processed": False, "status": "pending", "manual_review": True}
    replay = client.post(
        f"/api/v1/subscription/payments/{intent.json()['reference']}/manual-declaration",
        data={"payment_method": "orange_money", "transaction_reference": "ORANGE-TEST-REF-1"})
    assert replay.status_code == 200
    second = client.post("/api/v1/subscription/payment-intents",
        json={"plan_code": "basic", "months": 2})
    assert second.status_code == 200
    duplicate = client.post(
        f"/api/v1/subscription/payments/{second.json()['reference']}/manual-declaration",
        data={"payment_method": "orange_money", "transaction_reference": "ORANGE-TEST-REF-1"})
    assert duplicate.status_code == 409
    db = database()
    payment = db.scalar(select(SubscriptionPayment).where(
        SubscriptionPayment.reference == "ORANGE-TEST-REF-1"))
    assert payment is not None
    assert payment.status is PaymentStatus.pending
    assert payment.payment_method == "orange_money"
    assert db.scalar(select(Subscription).where(Subscription.user_id == customer.id)) is None
    assert db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "subscription.payment_declared")) is not None
    db.close()


def test_non_super_admin_cannot_read_manual_payment_configuration(client):
    response = client.get("/api/v1/admin/manual-payment-methods")
    assert response.status_code == 403
