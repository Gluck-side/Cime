import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import select

from app.models import Product, Sale, SubscriptionPlan, SyncConflict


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
