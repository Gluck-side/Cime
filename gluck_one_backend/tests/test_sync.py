import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import select

from app.models import (Product, Profile, Role, Sale, Subscription, SubscriptionPlan,
                        SubscriptionStatus, SyncConflict)


def event(event_id, kind, created_at, payload):
    return {"operation_id": str(event_id), "type": kind,
            "created_at": created_at.isoformat(), "payload": payload}


def test_sync_repeated_operation_is_one_sale_and_one_stock_change(client):
    product_id = uuid.uuid4()
    sale_id = uuid.uuid4()
    created = datetime.now(timezone.utc)
    product = event(product_id, "product.create", created, {"name": "riz", "unit": "sac",
        "purchase_price": 10000, "retail_price": 15000, "stock_quantity": "5"})
    sale = event(sale_id, "sale.create", created, {"items": [{"product_id": str(product_id), "quantity": "2"}],
        "amount_paid": 30000, "payment_method": "cash"})
    response = client.post("/api/v1/sync/push", json={"operations": [product, sale, sale]})
    assert response.status_code == 200
    assert [r["status"] for r in response.json()["results"]] == ["accepted", "accepted", "duplicate"]
    assert float(client.get("/api/v1/products").json()[0]["stock_quantity"]) == 3
    assert len(client.get("/api/v1/sales").json()) == 1


def test_sync_keeps_pre_expiry_operation_after_plan_expires(client, database):
    now = datetime.now(timezone.utc)
    user = client.current_user
    db = database()
    db.add(SubscriptionPlan(code="basic", label="Basique", monthly_price=3000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60, features={"voice_input": True}, active=True))
    from app.models import Subscription, SubscriptionStatus
    db.add(Subscription(user_id=user.id, plan_code="basic", status=SubscriptionStatus.active,
        started_at=now-timedelta(days=40), expires_at=now-timedelta(days=10), grace_days=7))
    db.commit()
    db.close()
    product_id = uuid.uuid4()
    operation_time = (now-timedelta(days=12)).isoformat()
    body = {"operations": [event(product_id, "product.create", datetime.fromisoformat(operation_time),
        {"name": "Riz", "unit": "sac", "purchase_price": 10000, "retail_price": 15000,
         "stock_quantity": "1"})]}
    result = client.post("/api/v1/sync/push", json=body).json()
    assert result["subscription_status"] == "discovery_after_expiry"
    assert result["results"][0]["status"] == "accepted"
    assert result["results"][0]["grandfathered"] is True


def test_stock_conflict_is_logged_and_not_acknowledged(client, database):
    product = client.post("/api/v1/products", json={"name": "Savon", "unit": "carton",
        "purchase_price": 500, "retail_price": 800, "stock_quantity": "1"}).json()
    operation_id = uuid.uuid4()
    now = datetime.now(timezone.utc)
    body = {"operations": [event(operation_id, "stock.adjust", now,
        {"product_id": product["id"], "quantity_delta": "-3", "note": "Erreur inventaire"})]}
    response = client.post("/api/v1/sync/push", json=body)
    assert response.json()["results"][0]["status"] == "conflict"
    assert response.json()["results"][0]["acknowledged"] is False
    db = database()
    conflict = db.scalar(select(SyncConflict).where(SyncConflict.operation_id == operation_id))
    assert conflict is not None
    assert float(db.scalar(select(Product).where(Product.id == uuid.UUID(product["id"]))).stock_quantity) == 1
    db.close()


def test_sync_product_update_edits_and_archives_without_changing_stock(client):
    product = client.post("/api/v1/products", json={"name": "Savon", "unit": "carton",
        "purchase_price": 500, "retail_price": 800, "stock_quantity": "4",
        "alert_threshold": "1"}).json()
    operation_id = uuid.uuid4()
    operation = event(operation_id, "product.update", datetime.now(timezone.utc), {
        "product_id": product["id"], "name": "Savon doux", "unit": "boîte",
        "purchase_price": 550, "retail_price": 900, "alert_threshold": "2",
        "archived": True})

    response = client.post("/api/v1/sync/push", json={"operations": [operation]})

    assert response.status_code == 200
    assert response.json()["results"][0]["status"] == "accepted"
    updated = client.get("/api/v1/sync/pull").json()["products"][0]
    assert updated["name"] == "Savon doux"
    assert updated["unit"] == "boîte"
    assert updated["purchase_price"] == 550
    assert updated["retail_price"] == 900
    assert updated["alert_threshold"] == "2.000"
    assert updated["stock_quantity"] == "4.000"
    assert updated["archived"] is True
    assert client.get("/api/v1/products").json() == []


def test_sync_stock_adjustment_accepts_decimal_point_from_mobile_client(client):
    product = client.post("/api/v1/products", json={"name": "Riz", "unit": "sac",
        "purchase_price": 1000, "retail_price": 1400, "stock_quantity": "2"}).json()
    operation = event(uuid.uuid4(), "stock.adjust", datetime.now(timezone.utc), {
        "product_id": product["id"], "quantity_delta": "-0.5",
        "note": "Inventaire physique"})

    response = client.post("/api/v1/sync/push", json={"operations": [operation]})

    assert response.status_code == 200
    assert response.json()["results"][0]["status"] == "accepted"
    assert client.get("/api/v1/products").json()[0]["stock_quantity"] == "1.500"


def test_discovery_sync_pull_hides_sales_older_than_visible_history(client):
    product = client.post("/api/v1/products", json={"name": "Huile", "unit": "bidon",
        "purchase_price": 1000, "retail_price": 1500, "stock_quantity": "5"}).json()
    old_sale = client.post("/api/v1/sales", json={"operation_id": str(uuid.uuid4()),
        "occurred_at": (datetime.now(timezone.utc)-timedelta(days=5)).isoformat(),
        "items": [{"product_id": product["id"], "quantity": 1}],
        "amount_paid": 1500, "payment_method": "cash"})
    assert old_sale.status_code == 201
    pulled = client.get("/api/v1/sync/pull")
    assert pulled.status_code == 200
    body = pulled.json()
    assert body["sales"] == []
    assert datetime.fromisoformat(body["history_visible_since"]) > datetime.now(timezone.utc)-timedelta(days=4)


def test_basic_sync_pull_restores_history_within_ten_year_plan_limit(client, database):
    now = datetime.now(timezone.utc)
    db = database()
    db.add(SubscriptionPlan(code="basic", label="Basique", monthly_price=3000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60, features={"offline": True}, active=True))
    db.add(Subscription(user_id=client.current_user.id, plan_code="basic",
        status=SubscriptionStatus.active, started_at=now-timedelta(days=30),
        expires_at=now+timedelta(days=30), grace_days=0))
    db.commit()
    db.close()

    product = client.post("/api/v1/products", json={"name": "Riz", "unit": "sac",
        "purchase_price": 1000, "retail_price": 1500, "stock_quantity": "5"}).json()
    in_range = client.post("/api/v1/sales", json={
        "operation_id": str(uuid.uuid4()),
        "occurred_at": (now-timedelta(days=3000)).isoformat(),
        "items": [{"product_id": product["id"], "quantity": 1}],
        "amount_paid": 1500, "payment_method": "cash"})
    out_of_range = client.post("/api/v1/sales", json={
        "operation_id": str(uuid.uuid4()),
        "occurred_at": (now-timedelta(days=3700)).isoformat(),
        "items": [{"product_id": product["id"], "quantity": 1}],
        "amount_paid": 1500, "payment_method": "cash"})
    assert in_range.status_code == 201
    assert out_of_range.status_code == 201

    pulled = client.get("/api/v1/sync/pull")
    assert pulled.status_code == 200
    body = pulled.json()
    sale_ids = {row["operation_id"] for row in body["sales"]}
    assert in_range.json()["operation_id"] in sale_ids
    assert out_of_range.json()["operation_id"] not in sale_ids
    history_floor = datetime.fromisoformat(body["history_visible_since"])
    assert now-timedelta(days=3651) <= history_floor <= now-timedelta(days=3649)



def test_sync_pull_returns_complete_changes_scoped_to_authenticated_user(client, database):
    product = client.post("/api/v1/products", json={"name": "Farine", "unit": "sac",
        "purchase_price": 8000, "retail_price": 10000, "stock_quantity": "6",
        "alert_threshold": "1", "category": "épicerie", "sku": "FAR-01"}).json()
    sale = client.post("/api/v1/sales", json={"operation_id": str(uuid.uuid4()),
        "items": [{"product_id": product["id"], "quantity": "2", "unit_price": 10000}],
        "amount_paid": 5000, "payment_method": "cash", "customer_name": "Client test",
        "due_date": (datetime.now(timezone.utc)+timedelta(days=7)).isoformat()})
    assert sale.status_code == 201
    expense = client.post("/api/v1/expenses", json={"operation_id": str(uuid.uuid4()),
        "label": "Transport", "category": "logistique", "amount": 250})
    assert expense.status_code == 201

    other_user = Profile(id=uuid.uuid4(), role=Role.merchant)
    db = database()
    db.add(other_user)
    db.commit()
    db.close()

    body = client.get("/api/v1/sync/pull").json()
    assert body["products"][0]["sku"] == "FAR-01"
    assert body["products"][0]["category"] == "épicerie"
    assert body["products"][0]["alert_threshold"] == "1.000"
    assert body["sales"][0]["customer_name"] == "Client test"
    assert body["sales"][0]["balance_due"] == 15000
    assert body["sales"][0]["items"][0]["product_name"] == "Farine"
    assert body["expenses"][0]["category"] == "logistique"

    from app.auth import current_profile
    from app.main import app
    app.dependency_overrides[current_profile] = lambda: other_user
    try:
        other_body = client.get("/api/v1/sync/pull").json()
        assert other_body["products"] == []
        assert other_body["sales"] == []
        assert other_body["expenses"] == []
    finally:
        app.dependency_overrides[current_profile] = lambda: client.current_user



def test_sync_purchase_is_idempotent_and_pull_returns_purchase_lines(client):
    product = client.post("/api/v1/products", json={"name": "Café", "unit": "paquet",
        "purchase_price": 100, "retail_price": 180, "stock_quantity": "2"}).json()
    purchase_id = uuid.uuid4()
    created = datetime.now(timezone.utc)
    operation = event(purchase_id, "purchase.create", created, {
        "items": [{"product_id": product["id"], "quantity": "1.500", "unit_cost": 200}],
        "amount_paid": 100, "supplier_name": "Grossiste test"})
    first = client.post("/api/v1/sync/push", json={"operations": [operation]})
    replay = client.post("/api/v1/sync/push", json={"operations": [operation]})
    assert first.json()["results"][0]["status"] == "accepted"
    assert replay.json()["results"][0]["status"] == "duplicate"
    stock = client.get("/api/v1/products").json()[0]
    assert float(stock["stock_quantity"]) == 3.5
    assert stock["average_cost"] == 142
    pulled = client.get("/api/v1/sync/pull").json()["purchases"]
    assert len(pulled) == 1
    assert pulled[0]["operation_id"] == str(purchase_id)
    assert pulled[0]["supplier_name"] == "Grossiste test"
    assert pulled[0]["balance_due"] == 200
    assert pulled[0]["items"][0]["product_name"] == "Café"
    assert pulled[0]["items"][0]["quantity"] == "1.500"

def test_sync_pull_since_includes_equal_timestamp_products_for_idempotent_cursor(client):
    product = client.post("/api/v1/products", json={"name": "Thé", "unit": "boîte",
        "purchase_price": 100, "retail_price": 150, "stock_quantity": "2"}).json()
    updated_at = product["updated_at"]
    response = client.get("/api/v1/sync/pull", params={"since": updated_at})
    assert response.status_code == 200
    assert any(row["id"] == product["id"] for row in response.json()["products"])



def test_sync_pull_uses_server_receipt_time_for_late_offline_sales(client):
    product = client.post("/api/v1/products", json={"name": "Mil", "unit": "sac",
        "purchase_price": 500, "retail_price": 800, "stock_quantity": "5"}).json()
    previous_cursor = datetime.now(timezone.utc) - timedelta(seconds=10)
    sale = client.post("/api/v1/sales", json={"operation_id": str(uuid.uuid4()),
        "occurred_at": (datetime.now(timezone.utc)-timedelta(days=2)).isoformat(),
        "items": [{"product_id": product["id"], "quantity": 1}],
        "amount_paid": 800, "payment_method": "cash"})
    assert sale.status_code == 201
    pulled = client.get("/api/v1/sync/pull", params={"since": previous_cursor.isoformat()}).json()
    assert len(pulled["sales"]) == 1
    occurred_at = datetime.fromisoformat(pulled["sales"][0]["occurred_at"])
    created_at = datetime.fromisoformat(pulled["sales"][0]["created_at"])
    if occurred_at.tzinfo is None:
        occurred_at = occurred_at.replace(tzinfo=timezone.utc)
    if created_at.tzinfo is None:
        created_at = created_at.replace(tzinfo=timezone.utc)
    assert occurred_at < previous_cursor
    assert created_at >= previous_cursor


def test_sync_pull_reports_truncation_instead_of_advancing_cursor_silently(client):
    for name in ("A", "B"):
        response = client.post("/api/v1/products", json={"name": name, "unit": "pièce",
            "purchase_price": 100, "retail_price": 150, "stock_quantity": "1"})
        assert response.status_code == 201
    pulled = client.get("/api/v1/sync/pull", params={"limit": 1}).json()
    assert len(pulled["products"]) == 1
    assert pulled["has_more"]["products"] is True
    next_cursor = pulled["next_cursors"]["products"]
    assert next_cursor["id"] == pulled["products"][0]["id"]
    assert all(pulled["has_more"][key] is False
        for key in ("sales", "purchases", "expenses", "conflicts"))
    next_response = client.get("/api/v1/sync/pull", params={"limit": 1,
        "products_after_updated_at": next_cursor["timestamp"],
        "products_after_id": next_cursor["id"], "snapshot": pulled["server_time"]})
    assert next_response.status_code == 200, next_response.text
    next_page = next_response.json()
    assert len(next_page["products"]) == 1
    assert next_page["products"][0]["id"] != pulled["products"][0]["id"]
    assert next_page["has_more"]["products"] is False
