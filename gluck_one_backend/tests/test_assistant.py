import uuid
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace

import pytest

from app.assistant import extract_numbers, parse_operation
from app.assistant_provider import LocalRulesProvider
from app.models import Subscription, SubscriptionPlan, SubscriptionStatus


RICE = SimpleNamespace(id=uuid.uuid4(), name="riz", unit="sac")
SOAP = SimpleNamespace(id=uuid.uuid4(), name="savon", unit="carton")


@pytest.mark.parametrize("phrase,expected", [
    ("j'ai vendu 3 sacs de riz à 15 000", "sale"),
    ("j'ai vendu trois sacs de riz à quinze mille", "sale"),
    ("vente de deux sacs de riz à 500 l'un", "sale"),
    ("j'ai vendu deux sacs de riz pour 45 000 au total", "sale"),
    ("j'ai vendu 1 sac de riz à 15000", "sale"),
    ("j'ai vendu 2,5 sacs de riz à 15 000", "sale"),
    ("j'ai vendu quatre sacs de riz à dix mille", "sale"),
    ("j'ai vendu cinq sacs de riz à 5000", "sale"),
    ("j'ai vendu six sacs de riz à six mille", "sale"),
    ("j'ai vendu sept sacs de riz à 7000", "sale"),
    ("j'ai vendu huit sacs de riz à huit mille", "sale"),
    ("j'ai vendu neuf sacs de riz à 9000", "sale"),
    ("j'ai vendu dix sacs de riz à dix mille", "sale"),
    ("j'ai vendu vingt sacs de riz à 1000", "sale"),
    ("j'ai vendu un sac de riss à 15 000", "sale"),
    ("j'ai acheté 4 cartons de savon à 2500", "purchase"),
    ("j'ai acheté vingt cartons de savon à deux mille", "purchase"),
    ("achat de trois cartons de savon à 15 000 au total", "purchase"),
    ("j'ai acheté deux cartons de savon", "purchase"),
    ("j'ai dépensé 3000 pour le transport", "expense"),
    ("j'ai dépensé trois mille pour le transport", "expense"),
    ("j'ai payé 5000 pour le loyer", "expense"),
    ("transport payé mille cinq cents", "expense"),
    ("il me doit quinze mille", "sale"),
    ("j'ai vendu un sac de riz à quinze mille", "sale"),
])
def test_french_phrases_return_operation_type(phrase, expected):
    result = parse_operation(phrase, [RICE, SOAP])
    assert result["type"] == expected


@pytest.mark.parametrize("phrase,expected", [
    ("trois", "3"),
    ("mille cinq cents", "1500"),
    ("quinze mille", "15000"),
    ("15 000", "15000"),
    ("15000", "15000"),
    ("2,5", "2.5"),
    ("quatre-vingt-dix", "90"),
])
def test_french_and_numeric_number_formats(phrase, expected):
    assert str(extract_numbers(phrase)[0][2]) == expected


def test_missing_amount_and_unknown_product_are_explicit_ambiguities():
    result = parse_operation("j'ai vendu trois sacs de farine", [RICE, SOAP])
    assert result["product_id"] is None
    assert len(result["ambiguities"]) >= 2


def test_two_similar_products_require_user_choice():
    products = [SimpleNamespace(id=uuid.uuid4(), name="riz rouge", unit="sac"),
                SimpleNamespace(id=uuid.uuid4(), name="riz brun", unit="sac")]
    result = parse_operation("j'ai vendu trois sacs de riz à 15 000", products)
    assert any("Plusieurs produits" in issue for issue in result["ambiguities"])


def test_parse_only_proposes_values_without_saving():
    result = parse_operation("j'ai vendu 3 sacs de riz à 15 000", [RICE])
    assert result["quantity"] == "3"
    assert result["unit_price"] == 15000
    assert result["total"] == 45000


def test_vigie_provider_boundary_defaults_to_local_rules_without_external_calls():
    provider = LocalRulesProvider()
    proposal = provider.propose("j'ai vendu 3 sacs de riz à 15 000", [RICE])
    assert provider.provider_id == "local_rules"
    assert provider.external is False
    assert proposal.type == "sale"
    assert proposal.total == 45000


def test_vendor_phrase_with_explicit_unit_price_is_parsed_for_quick_sale():
    result = parse_operation(
        "j'ai vendu 5 sacs du riz à 25000 francs l'unité", [RICE])
    assert result["product_id"] == str(RICE.id)
    assert result["quantity"] == "5"
    assert result["unit_price"] == 25000
    assert result["total"] == 125000
    assert not result["ambiguities"]


def test_purchase_of_packaged_oil_keeps_packaging_and_quantity_distinct():
    oil = SimpleNamespace(id=uuid.uuid4(), name="huile 20 litres",
                          unit="bidon de 20 litres")
    result = parse_operation(
        "j'ai acheté pour mettre en stock où j'ai acheté tout simplement 2 bidons d'huile de 20 litres chacun environ 20000 francs l'unité",
        [oil])
    assert result["product_id"] == str(oil.id)
    assert result["quantity"] == "2"
    assert result["unit"] == "bidon de 20 litres"
    assert result["unit_price"] == 20000
    assert result["total"] == 40000
    assert not result["ambiguities"]


def test_api_parse_is_read_only_until_explicit_confirmation(client):
    product = client.post("/api/v1/products", json={"name": "riz", "unit": "sac",
        "purchase_price": 10000, "retail_price": 15000, "stock_quantity": 5}).json()
    parsed = client.post("/api/v1/assistant/parse", json={"text": "j'ai vendu 2 sacs de riz à 15 000"})
    assert parsed.status_code == 200
    assert parsed.json()["saved"] is False
    assert parsed.json()["assistant"] == {
        "name": "VIGIE", "provider": "local_rules", "external": False}
    assert client.get("/api/v1/sales").json() == []
    confirmation = client.post("/api/v1/assistant/confirm", json={"operation_type": "sale",
        "sale": {"operation_id": str(uuid.uuid4()), "items": [{"product_id": product["id"], "quantity": 2}],
                 "amount_paid": 30000, "payment_method": "cash"}})
    assert confirmation.status_code == 200
    assert client.get("/api/v1/sales").json()[0]["total_amount"] == 30000


def test_api_confirmation_enforces_assistant_plan_feature(client, database):
    now = datetime.now(timezone.utc)
    db = database()
    db.add(SubscriptionPlan(code="basic", label="Basique", monthly_price=3000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60, features={"daily_summary": True}, active=True))
    db.add(Subscription(user_id=client.current_user.id, plan_code="basic",
        status=SubscriptionStatus.active, started_at=now,
        expires_at=now + timedelta(days=30), grace_days=7))
    db.commit()
    db.close()

    response = client.post("/api/v1/assistant/confirm", json={
        "operation_type": "expense",
        # A client cannot grant itself a feature by sending forged entitlement data.
        "features": {"voice_input": True},
        "expense": {"operation_id": str(uuid.uuid4()), "label": "Transport", "amount": 500},
    })
    assert response.status_code == 403
    assert response.json()["detail"]["code"] == "plan_required"
