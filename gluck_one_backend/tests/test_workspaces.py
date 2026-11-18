import hashlib
import uuid
from datetime import datetime, timedelta, timezone

import pytest
from fastapi import HTTPException
from app.auth import current_profile
from app.main import app
from app.models import (
    AdminAuditLog,
    AdminPermissionGrant,
    Expense,
    Product,
    Profile,
    Purchase,
    Role,
    Sale,
    Subscription,
    SubscriptionPlan,
    SubscriptionStatus,
    Workspace,
    WorkspaceInvitation,
    WorkspaceMember,
    WorkspaceRolePermission,
    WorkspaceSettings,
    WorkspaceType,
)
from app.workspace_routes import (ROLE_PERMISSIONS, WorkspaceCreate,
                                  create_workspace, ensure_personal_workspace)


def _enable_basic_multi_workspace(client, database):
    user = client.app.dependency_overrides[current_profile]()
    workspaces = client.get("/api/v1/workspaces").json()
    personal = next(row for row in workspaces if row["type"] == "personal")
    db = database()
    workspace_id = uuid.UUID(personal["id"])
    existing = db.query(Subscription).filter_by(workspace_id=workspace_id).first()
    if existing is None:
        db.add(Subscription(user_id=user.id, workspace_id=workspace_id,
            plan_code="basic", status=SubscriptionStatus.active,
            started_at=datetime.now(timezone.utc)-timedelta(days=1),
            expires_at=datetime.now(timezone.utc)+timedelta(days=30), grace_days=0))
        db.commit()
    db.close()


def _create_workspace(client, database, name, workspace_type="business"):
    _enable_basic_multi_workspace(client, database)
    response = client.post("/api/v1/workspaces", json={
        "name": name, "workspace_type": workspace_type,
    })
    assert response.status_code == 201, response.text
    return response.json()


def _set_workspace_seats(database, client, workspace_id: str, *, limit: int,
                         owner_included: bool = True):
    db = database()
    plan = db.get(SubscriptionPlan, "seat-test")
    if plan is None:
        plan = SubscriptionPlan(code="seat-test", label="Offre test", monthly_price=1000,
            max_products=0, max_operations_month=0, max_open_credits=0,
            history_days=30, voice_minutes=0, max_members=limit,
            owner_counts_toward_member_limit=owner_included, features={}, active=True)
        db.add(plan)
    else:
        plan.max_members = limit
        plan.owner_counts_toward_member_limit = owner_included
    db.add(Subscription(workspace_id=uuid.UUID(workspace_id),
        user_id=client.current_user.id, plan_code="seat-test",
        status=SubscriptionStatus.active, started_at=datetime.now(timezone.utc)-timedelta(days=1),
        expires_at=datetime.now(timezone.utc)+timedelta(days=30), grace_days=0))
    db.commit()
    db.close()


def test_new_user_gets_a_private_workspace_and_can_create_another(client, database):
    response = client.get("/api/v1/workspaces")
    assert response.status_code == 200
    personal = next(row for row in response.json() if row["type"] == "personal")
    denied = client.post("/api/v1/workspaces", json={"name": "Boutique A"})
    assert denied.status_code == 403
    assert denied.json()["detail"]["feature"] == "multi_workspace"
    _enable_basic_multi_workspace(client, database)
    created = client.post("/api/v1/workspaces", json={"name": "Boutique A"})
    assert created.status_code == 201, created.text
    assert created.json()["type"] == "business"
    listed = client.get("/api/v1/workspaces").json()
    assert {row["id"] for row in listed} == {personal["id"], created.json()["id"]}


def test_new_user_workspace_starts_without_demo_commercial_records(client, database):
    response = client.get("/api/v1/workspaces")
    assert response.status_code == 200
    personal = next(row for row in response.json() if row["type"] == "personal")
    workspace_id = uuid.UUID(personal["id"])

    db = database()
    try:
        for model in (Product, Sale, Purchase, Expense):
            assert db.query(model).filter_by(workspace_id=workspace_id).count() == 0
    finally:
        db.close()


@pytest.mark.parametrize(
    ("workspace_type", "name"),
    [
        ("business", "Commerce test"),
        ("family", "Famille test"),
        ("association", "Association test"),
        ("agriculture", "Ferme test"),
        ("livestock", "Élevage test"),
        ("delivery", "Livraison test"),
    ],
)
def test_user_can_create_supported_workspace_types(client, database, workspace_type, name):
    _enable_basic_multi_workspace(client, database)
    response = client.post(
        "/api/v1/workspaces",
        json={"name": name, "workspace_type": workspace_type},
    )

    assert response.status_code == 201, response.text
    assert response.json()["type"] == workspace_type
    listed = client.get("/api/v1/workspaces")
    assert any(row["id"] == response.json()["id"] for row in listed.json())


def test_multi_workspace_creation_requires_basic_entitlement_and_respects_admin_toggle(database):
    db = database()
    user = Profile(id=uuid.uuid4(), full_name="Compte multi-espace")
    db.add(user)
    db.commit()
    personal = ensure_personal_workspace(user.id, user.full_name, db)
    with pytest.raises(HTTPException) as discovery_denied:
        create_workspace(WorkspaceCreate(name="Ferme découverte", workspace_type="agriculture"),
                         user, db)
    assert discovery_denied.value.status_code == 403
    assert discovery_denied.value.detail["feature"] == "multi_workspace"
    with pytest.raises(HTTPException) as discovery_delivery_denied:
        create_workspace(WorkspaceCreate(name="Livraison découverte", workspace_type="delivery"),
                         user, db)
    assert discovery_delivery_denied.value.status_code == 403
    assert discovery_delivery_denied.value.detail["feature"] == "multi_workspace"

    basic = SubscriptionPlan(code="basic", label="Basique", monthly_price=3000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60, max_members=2,
        owner_counts_toward_member_limit=True, features={
            "multi_workspace": True, "workspace_delivery": True,
            "workspace_restaurant": True,
            "workspace_hospitality": True, "workspace_import_export": True}, active=True)
    db.add(basic)
    db.flush()
    db.add(Subscription(workspace_id=personal.id, user_id=user.id, plan_code="basic",
        status=SubscriptionStatus.active, started_at=datetime.now(timezone.utc)-timedelta(days=1),
        expires_at=datetime.now(timezone.utc)+timedelta(days=30), grace_days=0))
    db.commit()

    for workspace_type in (
            "business", "family", "association", "agriculture", "livestock", "delivery"):
        created = create_workspace(WorkspaceCreate(
            name=f"Espace {workspace_type}", workspace_type=workspace_type), user, db)
        assert created["type"] == workspace_type

    basic.features = {**basic.features, "workspace_delivery": False}
    db.commit()
    with pytest.raises(HTTPException) as delivery_entitlement_denied:
        create_workspace(WorkspaceCreate(name="Livraison désactivée", workspace_type="delivery"),
                         user, db)
    assert delivery_entitlement_denied.value.status_code == 403
    assert delivery_entitlement_denied.value.detail["feature"] == "workspace_delivery"
    basic.features = {**basic.features, "workspace_delivery": True}
    db.commit()
    for workspace_type, feature in (
            ("restaurant", "workspace_restaurant"),
            ("hospitality", "workspace_hospitality"),
            ("import_export", "workspace_import_export")):
        with pytest.raises(HTTPException) as basic_denied:
            create_workspace(WorkspaceCreate(name=f"Espace {workspace_type}",
                workspace_type=workspace_type), user, db)
        assert basic_denied.value.status_code == 403
        assert basic_denied.value.detail["feature"] == feature

    standard = SubscriptionPlan(code="standard", label="Standard", description="",
        monthly_price=7500, billing_period="monthly", period_months=1, sort_order=20,
        max_products=60, max_operations_month=500, max_open_credits=25,
        history_days=3650, voice_minutes=160, max_members=5,
        owner_counts_toward_member_limit=True,
        features={"multi_workspace": True, "workspace_restaurant": True,
            "workspace_hospitality": True, "workspace_import_export": True}, active=True)
    db.add(standard)
    db.flush()
    standard_started = datetime.now(timezone.utc)
    db.add(Subscription(workspace_id=personal.id, user_id=user.id, plan_code="standard",
        status=SubscriptionStatus.active, started_at=standard_started,
        expires_at=standard_started+timedelta(days=30), grace_days=0))
    db.commit()
    for workspace_type, feature in (
            ("restaurant", "workspace_restaurant"),
            ("hospitality", "workspace_hospitality"),
            ("import_export", "workspace_import_export")):
        with pytest.raises(HTTPException) as partial_workspace_denied:
            create_workspace(WorkspaceCreate(name=f"Espace {workspace_type}",
                workspace_type=workspace_type), user, db)
        assert partial_workspace_denied.value.status_code == 403
        assert partial_workspace_denied.value.detail["feature"] == feature
    standard.features = {**standard.features, "multi_workspace": False}
    db.commit()
    with pytest.raises(HTTPException) as multi_denied:
        create_workspace(WorkspaceCreate(name="Commerce bloqué", workspace_type="business"),
                         user, db)
    assert multi_denied.value.detail["feature"] == "multi_workspace"
    db.close()


def test_workspace_data_is_shared_only_with_active_authorized_members(client, database):
    workspace_id = _create_workspace(client, database, "Boutique partagée")["id"]
    headers = {"X-Workspace-ID": workspace_id}
    created = client.post("/api/v1/products", headers=headers, json={
        "name": "Riz", "unit": "sac", "purchase_price": 100,
        "retail_price": 150, "stock_quantity": "4"})
    assert created.status_code == 201, created.text

    viewer = Profile(id=uuid.uuid4())
    db = database()
    db.add(viewer)
    db.add(WorkspaceMember(workspace_id=uuid.UUID(workspace_id), user_id=viewer.id,
        role="viewer", status="active", invited_by=client.current_user.id,
        joined_at=datetime.now(timezone.utc)))
    db.commit()
    db.close()
    app.dependency_overrides[current_profile] = lambda: viewer
    try:
        visible = client.get("/api/v1/products", headers=headers)
        assert visible.status_code == 200
        assert [row["id"] for row in visible.json()] == [created.json()["id"]]
        denied = client.patch(f"/api/v1/products/{created.json()['id']}", headers=headers,
            json={"retail_price": 200})
        assert denied.status_code == 403
        assert denied.json()["detail"]["code"] == "workspace_permission_denied"
    finally:
        app.dependency_overrides[current_profile] = lambda: client.current_user


def test_cashier_can_record_shared_sale_without_broad_product_read(client, database):
    workspace_id = _create_workspace(client, database, "Boutique ventes")["id"]
    headers = {"X-Workspace-ID": workspace_id}
    product = client.post("/api/v1/products", headers=headers, json={
        "name": "Huile", "unit": "bouteille", "purchase_price": 200,
        "retail_price": 300, "stock_quantity": "4"}).json()
    cashier = Profile(id=uuid.uuid4())
    db = database()
    db.add(cashier)
    db.add(WorkspaceMember(workspace_id=uuid.UUID(workspace_id), user_id=cashier.id,
        role="cashier", status="active", invited_by=client.current_user.id,
        joined_at=datetime.now(timezone.utc)))
    db.commit()
    db.close()
    app.dependency_overrides[current_profile] = lambda: cashier
    try:
        assert client.get("/api/v1/products", headers=headers).status_code == 403
        sale = client.post("/api/v1/sales", headers=headers, json={
            "operation_id": str(uuid.uuid4()),
            "items": [{"product_id": product["id"], "quantity": "1"}],
            "amount_paid": 300, "payment_method": "cash"})
        assert sale.status_code == 201, sale.text
        assert client.get("/api/v1/sales", headers=headers).json()[0]["total_amount"] == 300
        pulled = client.get("/api/v1/sync/pull", headers=headers).json()
        assert len(pulled["products"]) == 1
        assert pulled["products"][0]["retail_price"] == 300
        assert pulled["products"][0]["purchase_price"] == 0
        assert pulled["products"][0]["average_cost"] == 0
        assert len(pulled["sales"]) == 1
        assert "unit_cost" not in pulled["sales"][0]["items"][0]
        assert pulled["purchases"] == []
        assert pulled["expenses"] == []
        assert client.get("/api/v1/summary/daily", headers=headers).status_code == 403
    finally:
        app.dependency_overrides[current_profile] = lambda: client.current_user
    stock = client.get("/api/v1/products", headers=headers)
    assert stock.status_code == 200
    assert stock.json()[0]["stock_quantity"] == "3.000"


def test_removed_membership_is_revoked_on_next_request(client, database):
    workspace_id = _create_workspace(client, database, "Espace révocable")["id"]
    member = Profile(id=uuid.uuid4())
    db = database()
    db.add(member)
    db.add(WorkspaceMember(workspace_id=uuid.UUID(workspace_id), user_id=member.id,
        role="viewer", status="active", invited_by=client.current_user.id))
    db.commit()
    membership = db.query(WorkspaceMember).filter_by(
        workspace_id=uuid.UUID(workspace_id), user_id=member.id).one()
    membership.status = "removed"
    db.commit()
    db.close()
    app.dependency_overrides[current_profile] = lambda: member
    try:
        assert client.get("/api/v1/products", headers={"X-Workspace-ID": workspace_id}).status_code == 404
    finally:
        app.dependency_overrides[current_profile] = lambda: client.current_user


def test_sync_push_and_pull_are_scoped_to_selected_workspace(client, database):
    workspace_id = _create_workspace(client, database, "Espace synchronisé")["id"]
    manager = Profile(id=uuid.uuid4())
    db = database()
    db.add(manager)
    db.add(WorkspaceMember(workspace_id=uuid.UUID(workspace_id), user_id=manager.id,
        role="manager", status="active", invited_by=client.current_user.id,
        joined_at=datetime.now(timezone.utc)))
    db.commit()
    db.close()
    app.dependency_overrides[current_profile] = lambda: manager
    event_id = uuid.uuid4()
    event = {"operation_id": str(event_id), "type": "expense.create",
        "created_at": datetime.now(timezone.utc).isoformat(),
        "payload": {"label": "Transport", "amount": 125}}
    headers = {"X-Workspace-ID": workspace_id}
    try:
        pushed = client.post("/api/v1/sync/push", headers=headers,
            json={"operations": [event]})
        assert pushed.status_code == 200, pushed.text
        assert pushed.json()["results"][0]["status"] == "accepted"
    finally:
        app.dependency_overrides[current_profile] = lambda: client.current_user
    shared = client.get("/api/v1/sync/pull", headers=headers).json()
    personal = client.get("/api/v1/sync/pull").json()
    assert [row["operation_id"] for row in shared["expenses"]] == [str(event_id)]
    assert personal["expenses"] == []


def test_manual_subscription_request_and_approval_are_bound_to_workspace(client, database):
    workspace_id = _create_workspace(client, database, "Entreprise abonnée")["id"]
    headers = {"X-Workspace-ID": workspace_id}
    request = client.post("/api/v1/subscription/payment-requests", headers=headers, json={
        "plan_code": "basic", "months": 1, "amount": 3000,
        "payment_method": "orange_money", "reference": "WS-PAYMENT-001"})
    assert request.status_code == 201, request.text
    payment_id = request.json()["id"]
    db = database()
    owner = db.get(Profile, client.current_user.id)
    owner.role = Role.admin
    client.current_user.role = Role.admin
    db.add(AdminPermissionGrant(user_id=owner.id, permission_key="payments.review",
        granted_by=owner.id))
    db.commit()
    db.close()
    approved = client.post(f"/api/v1/admin/payments/{payment_id}/approve", json={
        "justification": "Virement contrôlé sur le compte marchand de test"})
    assert approved.status_code == 200, approved.text
    db = database()
    subscription = db.query(Subscription).filter_by(workspace_id=uuid.UUID(workspace_id)).one()
    assert subscription.user_id == client.current_user.id
    db.close()
    state = client.get("/api/v1/subscription/me", headers=headers)
    assert state.status_code == 200
    assert state.json()["plan"]["code"] == "basic"


def test_non_member_and_suspended_member_cannot_select_workspace(client, database):
    workspace_id = _create_workspace(client, database, "Espace privé")["id"]
    headers = {"X-Workspace-ID": workspace_id}
    outsider = Profile(id=uuid.uuid4())
    db = database()
    db.add(outsider)
    db.commit()
    db.close()
    app.dependency_overrides[current_profile] = lambda: outsider
    try:
        assert client.get("/api/v1/products", headers=headers).status_code == 404
    finally:
        app.dependency_overrides[current_profile] = lambda: client.current_user

    db = database()
    db.add(WorkspaceMember(workspace_id=uuid.UUID(workspace_id), user_id=outsider.id,
        role="admin", status="suspended", invited_by=client.current_user.id))
    db.commit()
    db.close()
    app.dependency_overrides[current_profile] = lambda: outsider
    try:
        assert client.get("/api/v1/products", headers=headers).status_code == 404
    finally:
        app.dependency_overrides[current_profile] = lambda: client.current_user


def test_workspace_header_cannot_move_product_between_tenants(client, database):
    first = _create_workspace(client, database, "Espace A")["id"]
    second = _create_workspace(client, database, "Espace B")["id"]
    product = client.post("/api/v1/products", headers={"X-Workspace-ID": first}, json={
        "name": "Produit A", "unit": "pièce", "purchase_price": 1,
        "retail_price": 2, "stock_quantity": "3"}).json()
    response = client.get("/api/v1/products", headers={"X-Workspace-ID": second})
    assert response.status_code == 200
    assert all(row["id"] != product["id"] for row in response.json())
    cross_workspace_sale = client.post("/api/v1/sales", headers={"X-Workspace-ID": second}, json={
        "operation_id": str(uuid.uuid4()),
        "items": [{"product_id": product["id"], "quantity": 1}],
        "amount_paid": 2, "payment_method": "cash"})
    assert cross_workspace_sale.status_code == 404


def test_workspace_role_permissions_match_seeded_rls_contract(client, database):
    client.get("/api/v1/workspaces")
    db = database()
    actual = {(row.role, row.permission_key) for row in db.query(WorkspaceRolePermission)
              if row.allowed}
    expected = {(role, permission) for role, permissions in ROLE_PERMISSIONS.items()
                for permission in permissions}
    assert actual == expected
    db.close()


def test_member_seat_quota_fails_closed_until_plan_and_owner_rule_are_configured(client, database):
    workspace_id = _create_workspace(client, database, "Invitations verrouillées")["id"]
    response = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "+22670000001", "role": "seller"})
    assert response.status_code == 409
    assert response.json()["detail"]["code"] == "member_limit_unconfigured"
    seats = client.get(f"/api/v1/workspaces/{workspace_id}/seats")
    assert seats.status_code == 200
    assert seats.json()["status"] == "unconfigured"
    assert seats.json()["limit"] is None
    assert seats.json()["owner_included"] is None


def test_pending_invitations_reserve_seats_and_limit_is_checked_on_server(client, database):
    workspace_id = _create_workspace(client, database, "Quota d’équipe")["id"]
    _set_workspace_seats(database, client, workspace_id, limit=2, owner_included=True)
    created = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "+22670000001", "role": "seller"})
    assert created.status_code == 201, created.text
    body = created.json()
    assert body["delivery"] == "manual_copy_required"
    db = database()
    invite = db.get(WorkspaceInvitation, uuid.UUID(body["id"]))
    assert invite.token_hash == hashlib.sha256(body["token"].encode()).hexdigest()
    assert body["token"] not in invite.token_hash
    db.close()
    duplicate = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "+22670000001", "role": "viewer"})
    assert duplicate.status_code == 409
    full = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "+22670000002", "role": "viewer"})
    assert full.status_code == 409
    assert full.json()["detail"]["code"] == "member_limit_reached"
    assert client.get(f"/api/v1/workspaces/{workspace_id}/seats").json() == {
        "workspace_id": workspace_id, "limit": 2, "used": 2, "remaining": 0,
        "status": "limit_reached", "owner_included": True}


def test_invitation_acceptance_revocation_and_leaving_preserve_personal_account(client, database):
    workspace_id = _create_workspace(client, database, "Entreprise invitation")["id"]
    _set_workspace_seats(database, client, workspace_id, limit=2, owner_included=True)
    invited = Profile(id=uuid.uuid4(), phone_number="+22670112233", full_name="Membre invité")
    db = database(); db.add(invited); db.commit(); db.close()
    app.dependency_overrides[current_profile] = lambda: invited
    personal_spaces = client.get("/api/v1/workspaces").json()
    personal = next(row for row in personal_spaces if row["type"] == "personal")
    app.dependency_overrides[current_profile] = lambda: client.current_user
    response = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": invited.phone_number, "role": "seller"})
    assert response.status_code == 201, response.text
    token = response.json()["token"]
    app.dependency_overrides[current_profile] = lambda: invited
    accepted = client.post("/api/v1/workspaces/invitations/accept", json={"token": token})
    assert accepted.status_code == 200, accepted.text
    assert accepted.json()["status"] == "accepted"
    visible_workspaces = client.get("/api/v1/workspaces").json()
    assert next(row for row in visible_workspaces if row["id"] == workspace_id)["role"] == "seller"
    app.dependency_overrides[current_profile] = lambda: client.current_user
    membership = next(row for row in client.get(
        f"/api/v1/workspaces/{workspace_id}/members").json() if row["user_id"] == str(invited.id))
    assert membership["is_owner"] is False
    assert membership["phone_number"] == invited.phone_number
    app.dependency_overrides[current_profile] = lambda: invited
    left = client.delete(f"/api/v1/workspaces/{workspace_id}/membership",
        headers={"X-Workspace-ID": workspace_id})
    assert left.status_code == 204
    assert [row["id"] for row in client.get("/api/v1/workspaces").json()] == [personal["id"]]
    assert client.get("/api/v1/products", headers={"X-Workspace-ID": workspace_id}).status_code == 404
    db = database()
    assert db.get(Profile, invited.id) is not None
    assert db.query(Workspace).filter_by(id=uuid.UUID(personal["id"]), owner_user_id=invited.id).one()
    assert db.query(WorkspaceMember).filter_by(workspace_id=uuid.UUID(workspace_id),
        user_id=invited.id).one().status == "removed"
    assert db.query(AdminAuditLog).filter_by(workspace_id=uuid.UUID(workspace_id)).count() >= 2
    db.close()
    app.dependency_overrides[current_profile] = lambda: client.current_user


def test_invitation_rejection_expiry_renewal_and_revocation(client, database):
    workspace_id = _create_workspace(client, database, "Cycle des invitations")["id"]
    _set_workspace_seats(database, client, workspace_id, limit=5, owner_included=False)

    def create(phone):
        response = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
            "phone_number": phone, "role": "viewer"})
        assert response.status_code == 201, response.text
        return response.json()

    reject_invite = create("+22670000011")
    reject_user = Profile(id=uuid.uuid4(), phone_number="+22670000011")
    db = database(); db.add(reject_user); db.commit(); db.close()
    app.dependency_overrides[current_profile] = lambda: reject_user
    rejected = client.post("/api/v1/workspaces/invitations/reject", json={"token": reject_invite["token"]})
    assert rejected.status_code == 200 and rejected.json()["status"] == "rejected"

    app.dependency_overrides[current_profile] = lambda: client.current_user
    expired = create("+22670000012")
    db = database(); row = db.get(WorkspaceInvitation, uuid.UUID(expired["id"]))
    row.expires_at = datetime.now(timezone.utc) - timedelta(minutes=1); db.commit(); db.close()
    app.dependency_overrides[current_profile] = lambda: Profile(id=uuid.uuid4(), phone_number="+22670000012")
    too_late = client.post("/api/v1/workspaces/invitations/accept", json={"token": expired["token"]})
    assert too_late.status_code == 410
    app.dependency_overrides[current_profile] = lambda: client.current_user
    renewed = client.post(f"/api/v1/workspaces/{workspace_id}/invitations/{expired['id']}/renew")
    assert renewed.status_code == 200, renewed.text
    assert renewed.json()["token"] != expired["token"]
    app.dependency_overrides[current_profile] = lambda: Profile(id=uuid.uuid4(), phone_number="+22670000012")
    old_code = client.post("/api/v1/workspaces/invitations/accept", json={"token": expired["token"]})
    assert old_code.status_code == 404
    app.dependency_overrides[current_profile] = lambda: client.current_user
    revoked = client.delete(f"/api/v1/workspaces/{workspace_id}/invitations/{renewed.json()['id']}")
    assert revoked.status_code == 204
    app.dependency_overrides[current_profile] = lambda: Profile(id=uuid.uuid4(), phone_number="+22670000012")
    invalidated = client.post("/api/v1/workspaces/invitations/accept", json={"token": renewed.json()["token"]})
    assert invalidated.status_code == 409
    app.dependency_overrides[current_profile] = lambda: client.current_user
    db = database()
    statuses = {row.phone_number: row.status for row in db.query(WorkspaceInvitation).all()}
    assert statuses["+22670000011"] == "rejected"
    assert statuses["+22670000012"] == "revoked"
    db.close()


def test_user_has_independent_roles_in_two_workspaces_and_revocation_is_local(client, database):
    first = _create_workspace(client, database, "Rôle vendeur")["id"]
    second = _create_workspace(client, database, "Rôle consultation")["id"]
    _set_workspace_seats(database, client, first, limit=3)
    _set_workspace_seats(database, client, second, limit=3)
    person = Profile(id=uuid.uuid4(), phone_number="+22670223344")
    db = database(); db.add(person); db.commit(); db.close()
    created = []
    for workspace_id, role in ((first, "seller"), (second, "viewer")):
        response = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
            "phone_number": person.phone_number, "role": role})
        assert response.status_code == 201, response.text
        created.append(response.json())
    app.dependency_overrides[current_profile] = lambda: person
    for invite in created:
        accepted = client.post("/api/v1/workspaces/invitations/accept", json={"token": invite["token"]})
        assert accepted.status_code == 200, accepted.text
    rows = {row["id"]: row["role"] for row in client.get("/api/v1/workspaces").json()}
    assert rows[first] == "seller" and rows[second] == "viewer"
    app.dependency_overrides[current_profile] = lambda: client.current_user
    members = client.get(f"/api/v1/workspaces/{first}/members").json()
    seller_membership = next(row for row in members if row["user_id"] == str(person.id))
    removed = client.delete(f"/api/v1/workspaces/{first}/members/{seller_membership['id']}")
    assert removed.status_code == 204
    app.dependency_overrides[current_profile] = lambda: person
    remaining = {row["id"]: row["role"] for row in client.get("/api/v1/workspaces").json()}
    assert first not in remaining and remaining[second] == "viewer"
    assert client.get("/api/v1/products", headers={"X-Workspace-ID": first}).status_code == 404
    assert client.get("/api/v1/products", headers={"X-Workspace-ID": second}).status_code in {200, 403}
    app.dependency_overrides[current_profile] = lambda: client.current_user


def test_invitation_identity_permissions_and_owner_protection(client, database):
    workspace_id = _create_workspace(client, database, "Sécurité invitations")["id"]
    _set_workspace_seats(database, client, workspace_id, limit=3)
    owner_members = client.get(f"/api/v1/workspaces/{workspace_id}/members").json()
    owner_row = next(row for row in owner_members if row["is_owner"])
    owner_remove = client.delete(f"/api/v1/workspaces/{workspace_id}/members/{owner_row['id']}")
    assert owner_remove.status_code == 409
    owner_leave = client.delete(f"/api/v1/workspaces/{workspace_id}/membership",
        headers={"X-Workspace-ID": workspace_id})
    assert owner_leave.status_code == 409

    target = Profile(id=uuid.uuid4(), phone_number="+22670334455")
    other = Profile(id=uuid.uuid4(), phone_number="+22670334466")
    db = database(); db.add_all([target, other]); db.commit(); db.close()
    invite = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": target.phone_number, "role": "viewer"})
    assert invite.status_code == 201
    assert client.get("/api/v1/products", headers={"X-Workspace-ID": workspace_id}).status_code == 200
    app.dependency_overrides[current_profile] = lambda: other
    mismatch = client.post("/api/v1/workspaces/invitations/accept", json={"token": invite.json()["token"]})
    assert mismatch.status_code == 403
    assert mismatch.json()["detail"]["code"] == "workspace_invitation_identity_mismatch"
    assert client.get("/api/v1/products", headers={"X-Workspace-ID": workspace_id}).status_code == 404
    app.dependency_overrides[current_profile] = lambda: client.current_user
    invalid_number = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "70334455", "role": "viewer"})
    assert invalid_number.status_code == 422
    db = database()
    invitation = db.query(WorkspaceInvitation).filter_by(workspace_id=uuid.UUID(workspace_id)).one()
    assert invitation.status == "pending"
    assert db.query(WorkspaceMember).filter_by(workspace_id=uuid.UUID(workspace_id),
        user_id=other.id).count() == 0
    db.close()


def test_owner_exclusion_seat_policy_reserves_only_invited_members(client, database):
    workspace_id = _create_workspace(client, database, "Siège sans propriétaire")["id"]
    _set_workspace_seats(database, client, workspace_id, limit=1, owner_included=False)
    target = Profile(id=uuid.uuid4(), phone_number="+22670445566")
    db = database(); db.add(target); db.commit(); db.close()
    invite = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": target.phone_number, "role": "viewer"})
    assert invite.status_code == 201, invite.text
    app.dependency_overrides[current_profile] = lambda: target
    accepted = client.post("/api/v1/workspaces/invitations/accept", json={"token": invite.json()["token"]})
    assert accepted.status_code == 200, accepted.text
    app.dependency_overrides[current_profile] = lambda: client.current_user
    seats = client.get(f"/api/v1/workspaces/{workspace_id}/seats")
    assert seats.json()["owner_included"] is False
    assert seats.json()["limit"] == 1 and seats.json()["used"] == 1
    full = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "+22670445567", "role": "viewer"})
    assert full.status_code == 409


def test_plan_edit_keeps_existing_member_quota_snapshot_and_limits_new_invitations(client, database):
    workspace_id = _create_workspace(client, database, "Baisse du quota")["id"]
    _set_workspace_seats(database, client, workspace_id, limit=3, owner_included=True)
    existing = Profile(id=uuid.uuid4(), phone_number="+22670445568")
    db = database()
    db.add(existing)
    db.flush()
    db.add(WorkspaceMember(workspace_id=uuid.UUID(workspace_id), user_id=existing.id,
        role="viewer", status="active", invited_by=client.current_user.id))
    admin = db.get(Profile, client.current_user.id)
    assert admin is not None
    admin.role = Role.super_admin
    client.current_user.role = Role.super_admin
    db.commit()
    assert db.query(WorkspaceMember).filter_by(workspace_id=uuid.UUID(workspace_id),
        user_id=existing.id, status="active").count() == 1
    db.close()

    updated = client.put("/api/v1/admin/plans/seat-test", json={
        "label": "Offre test", "monthly_price": 1000,
        "billing_period": "monthly", "period_months": 1,
        "max_products": 0, "max_operations_month": 0, "max_open_credits": 0,
        "history_days": 30, "voice_minutes": 0,
        "max_members": 1, "owner_counts_toward_member_limit": True,
        "features": {}, "active": True,
    })
    assert updated.status_code == 200, updated.text

    seats = client.get(f"/api/v1/workspaces/{workspace_id}/seats")
    assert seats.json()["limit"] == 3
    assert seats.json()["used"] == 2
    one_remaining = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "+22670445569", "role": "viewer"})
    assert one_remaining.status_code == 201
    blocked = client.post(f"/api/v1/workspaces/{workspace_id}/invitations", json={
        "phone_number": "+22670445570", "role": "viewer"})
    assert blocked.status_code == 409
    assert blocked.json()["detail"]["code"] == "member_limit_reached"

