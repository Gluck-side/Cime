import uuid
import time
from datetime import datetime, timedelta, timezone

import jwt
from sqlalchemy import select

from app.models import Product, Profile


def product_payload(name="Riz", stock="10", cost=100, price=200):
    return {"name": name, "unit": "sac", "purchase_price": cost, "retail_price": price,
            "stock_quantity": stock, "alert_threshold": "2"}


def test_product_sale_idempotency_stock_and_distinct_daily_metrics(client):
    created = client.post("/api/v1/products", json=product_payload()).json()
    operation_id = str(uuid.uuid4())
    sale = {"operation_id": operation_id, "items": [{"product_id": created["id"], "quantity": "2"}],
            "amount_paid": 400, "payment_method": "cash"}
    first = client.post("/api/v1/sales", json=sale)
    second = client.post("/api/v1/sales", json=sale)
    assert first.status_code == 201 and second.status_code == 201
    assert first.json()["id"] == second.json()["id"]
    refreshed = client.get("/api/v1/products").json()[0]
    assert float(refreshed["stock_quantity"]) == 8

    expense = {"operation_id": str(uuid.uuid4()), "label": "Transport", "amount": 50}
    assert client.post("/api/v1/expenses", json=expense).status_code == 201
    summary = client.get("/api/v1/summary/daily").json()
    assert summary["revenue"] == 400
    assert summary["cash_received"] == 400
    assert summary["gross_profit_estimate"] == 200
    assert summary["estimated_profit"] == 150
    assert summary["cash_net_flow_day"] == 350


def test_purchase_increases_stock_and_updates_weighted_average_cost(client, database):
    created = client.post("/api/v1/products", json=product_payload()).json()
    payload = {"operation_id": str(uuid.uuid4()), "amount_paid": 1000,
               "supplier_name": "Grossiste", "items": [{"product_id": created["id"],
               "quantity": "10", "unit_cost": 200}]}
    response = client.post("/api/v1/purchases", json=payload)
    assert response.status_code == 201
    db = database()
    product = db.scalar(select(Product).where(Product.id == uuid.UUID(created["id"])))
    assert float(product.stock_quantity) == 20
    assert product.average_cost == 150
    db.close()


def test_profile_data_is_isolated_by_user(client):
    client.post("/api/v1/products", json=product_payload(name="Produit privé"))
    other_user = client.current_user.__class__(id=uuid.uuid4())
    from app.auth import current_profile
    client.app.dependency_overrides[current_profile] = lambda: other_user
    assert client.get("/api/v1/products").json() == []


def test_credit_requires_customer_and_due_date(client):
    created = client.post("/api/v1/products", json=product_payload()).json()
    payload = {"operation_id": str(uuid.uuid4()), "items": [{"product_id": created["id"], "quantity": 1}],
               "amount_paid": 0}
    response = client.post("/api/v1/sales", json=payload)
    assert response.status_code == 422
    assert "client" in response.json()["detail"].lower()


def test_user_metadata_cannot_grant_admin_role(client, database):
    from app.auth import current_profile
    from app.config import settings
    settings.cache_clear()
    client.app.dependency_overrides.pop(current_profile)
    user_id = uuid.uuid4()
    db = database()
    db.add(Profile(id=user_id))
    db.commit()
    db.close()
    token = jwt.encode({"sub": str(user_id), "session_id": str(uuid.uuid4()),
        "iss": "https://test-project.supabase.co/auth/v1",
        "aud": "authenticated", "role": "authenticated", "exp": int(time.time()) + 120,
        "user_metadata": {"role": "admin"}}, "test-only-secret-key-with-32-bytes-or-more", algorithm="HS256")
    response = client.get("/api/v1/me", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 200
    assert response.json()["role"] == "merchant"
    settings.cache_clear()


def test_discovery_plan_limits_products_to_five(client):
    for index in range(5):
        assert client.post("/api/v1/products", json=product_payload(name=f"Produit {index}")).status_code == 201
    denied = client.post("/api/v1/products", json=product_payload(name="Sixième"))
    assert denied.status_code == 403
    assert denied.json()["detail"]["code"] == "plan_limit_reached"


def test_discovery_plan_limits_open_credits_but_allows_paid_sales(client):
    created = client.post("/api/v1/products", json=product_payload(stock="10")).json()
    due_date = (datetime.now(timezone.utc) + timedelta(days=7)).isoformat()
    for index in range(5):
        response = client.post("/api/v1/sales", json={
            "operation_id": str(uuid.uuid4()),
            "items": [{"product_id": created["id"], "quantity": 1}],
            "amount_paid": 0, "payment_method": "cash",
            "customer_name": f"Client {index}", "due_date": due_date,
        })
        assert response.status_code == 201

    denied = client.post("/api/v1/sales", json={
        "operation_id": str(uuid.uuid4()),
        "items": [{"product_id": created["id"], "quantity": 1}],
        "amount_paid": 0, "payment_method": "cash",
        "customer_name": "Client supplémentaire", "due_date": due_date,
    })
    assert denied.status_code == 403
    assert denied.json()["detail"]["code"] == "plan_limit_reached"

    paid = client.post("/api/v1/sales", json={
        "operation_id": str(uuid.uuid4()),
        "items": [{"product_id": created["id"], "quantity": 1}],
        "amount_paid": 200, "payment_method": "cash",
    })
    assert paid.status_code == 201


def test_merchant_cannot_access_admin_plan_management(client):
    response = client.get("/api/v1/admin/plans")
    assert response.status_code == 403


def test_admin_web_origin_is_allowed_by_cors(client):
    response = client.options("/api/v1/admin/overview", headers={
        "Origin": "http://localhost:5173",
        "Access-Control-Request-Method": "GET",
        "Access-Control-Request-Headers": "authorization,content-type",
    })
    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == "http://localhost:5173"
