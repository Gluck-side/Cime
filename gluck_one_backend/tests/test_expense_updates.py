import uuid
from datetime import datetime, timedelta, timezone

from app.models import Expense


def test_owner_can_see_and_edit_expenses_for_seven_days(client):
    workspaces = client.get("/api/v1/workspaces").json()
    personal = next(row for row in workspaces if row["type"] == "personal")
    assert personal["role"] == "owner"
    assert "expenses.update" in personal["permissions"]

    created = client.post("/api/v1/expenses", json={
        "operation_id": str(uuid.uuid4()), "label": "Transport",
        "category": "déplacement", "amount": 1500,
    })
    assert created.status_code == 201, created.text
    expense_id = created.json()["id"]
    updated = client.patch(f"/api/v1/expenses/{expense_id}", json={
        "amount": 2000, "note": "Correction du montant",
    })
    assert updated.status_code == 200, updated.text
    assert updated.json()["amount"] == 2000
    assert updated.json()["note"] == "Correction du montant"


def test_owner_cannot_edit_expense_after_seven_days(client, database):
    created = client.post("/api/v1/expenses", json={
        "operation_id": str(uuid.uuid4()), "label": "Transport", "amount": 1500,
    }).json()
    db = database()
    expense = db.get(Expense, uuid.UUID(created["id"]))
    expense.created_at = datetime.now(timezone.utc) - timedelta(days=8)
    db.commit()
    db.close()

    expense_id = created["id"]
    response = client.patch(f"/api/v1/expenses/{expense_id}", json={"amount": 2000})
    assert response.status_code == 409
    assert response.json()["detail"]["code"] == "expense_edit_window_expired"


def test_expense_update_can_be_sent_through_offline_sync(client):
    created = client.post("/api/v1/expenses", json={
        "operation_id": str(uuid.uuid4()), "label": "Transport", "amount": 1500,
    }).json()
    operation_id = uuid.uuid4()
    operation = {
        "operation_id": str(operation_id), "type": "expense.update",
        "created_at": datetime.now(timezone.utc).isoformat(),
        "payload": {"expense_id": created["id"], "amount": 2500},
    }
    response = client.post("/api/v1/sync/push", json={"operations": [operation]})
    assert response.status_code == 200, response.text
    assert response.json()["results"][0]["status"] == "accepted"
    pulled = client.get("/api/v1/sync/pull").json()
    assert pulled["expenses"][0]["amount"] == 2500
