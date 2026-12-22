import uuid
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from types import SimpleNamespace

import pytest

from app.assistant import extract_numbers, parse_operation
from app.assistant_routes import confirm_operation, parse_text
from app.assistant_provider import CloudflareWorkersAIProvider, LocalRulesProvider
from app.models import (
    PaymentMethod,
    Profile,
    Product,
    Purchase,
    Role,
    Sale,
    SaleItem,
    SalePayment,
    Subscription,
    SubscriptionPlan,
    SubscriptionStatus,
    Workspace,
    WorkspaceType,
)
from app.routers import create_product
from app.schemas import (AssistantConfirmRequest, AssistantParseRequest,
                         AssistantParseResponse, ProductCreate)
from app.workspace_routes import WorkspaceContext


RICE = SimpleNamespace(id=uuid.uuid4(), name="riz", unit="sac")
SOAP = SimpleNamespace(id=uuid.uuid4(), name="savon", unit="carton")


def test_vigie_qwen_default_model_and_greeting_chat(monkeypatch):
    monkeypatch.setenv("CLOUDFLARE_ACCOUNT_ID", "a" * 32)
    monkeypatch.setenv("CLOUDFLARE_API_TOKEN", "test-token")
    monkeypatch.delenv("CLOUDFLARE_AI_MODEL", raising=False)

    class Response:
        def raise_for_status(self):
            return None

        def json(self):
            return {"success": True, "result": {"response": "Bonjour, comment puis-je vous aider ?"}}

    captured = {}

    def fake_post(endpoint, **kwargs):
        captured["endpoint"] = endpoint
        captured.update(kwargs)
        return Response()

    monkeypatch.setattr("app.assistant_provider.httpx.post", fake_post)
    provider = CloudflareWorkersAIProvider()
    assert provider.model == "@cf/qwen/qwen3.8-27b"
    assert provider.chat("Salut VIGIE", [{"role": "user", "content": "Bonjour"}]) == (
        "Bonjour, comment puis-je vous aider ?")
    assert "/@cf/qwen/qwen3.8-27b" in captured["endpoint"]
    assert [m["role"] for m in captured["json"]["messages"]] == ["system", "user", "user"]


def test_vigie_parse_endpoint_returns_conversation_without_confirmation(database, monkeypatch):
    db = database()
    user = Profile(id=uuid.uuid4(), role=Role.merchant)
    workspace_type = WorkspaceType(code="business", label="Commerce", enabled=True)
    workspace = Workspace(id=uuid.uuid4(), workspace_type="business", name="Épicerie",
        owner_user_id=user.id, created_by=user.id)
    db.add_all([user, workspace_type, workspace]); db.commit()
    context = WorkspaceContext(id=workspace.id, owner_user_id=user.id, role="owner",
        is_owner=True, permissions=frozenset())
    monkeypatch.setattr("app.assistant_routes.require_feature", lambda *args, **kwargs: None)
    monkeypatch.setattr("app.assistant_routes.require_workspace_permission", lambda *args, **kwargs: None)

    class ChatProvider:
        provider_id = "cloudflare_workers_ai"
        external = True

        def chat(self, text, history=()):
            assert text == "Salut VIGIE"
            assert history == [{"role": "user", "content": "Bonjour"}]
            return "Bonjour ! Comment puis-je vous aider ?"

    result = parse_text(AssistantParseRequest(text="Salut VIGIE", history=[
        {"role": "user", "content": "Bonjour"}]), user, context, db, ChatProvider())
    parsed = AssistantParseResponse.model_validate(result)
    assert parsed.response_kind == "conversation"
    assert parsed.requires_confirmation is False
    assert parsed.saved is False
    assert parsed.proposal.type == "unknown"
    assert parsed.assistant.external is True
    db.close()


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


def test_fuzzy_product_match_is_proposed_but_requires_review():
    result = parse_operation("j'ai vendu trois sacs de rzi à 15 000", [RICE])
    assert result["product_id"] == str(RICE.id)
    assert any("Vérifiez le produit proposé" in issue for issue in result["ambiguities"])


def test_parse_only_proposes_values_without_saving():
    result = parse_operation("j'ai vendu 3 sacs de riz à 15 000", [RICE])
    assert result["quantity"] == "3"
    assert result["unit_price"] == 15000
    assert result["total"] == 45000


def test_vigie_uses_catalog_retail_price_to_estimate_sale_total():
    priced_rice = SimpleNamespace(id=uuid.uuid4(), name="riz", unit="sac",
        retail_price=25000, purchase_price=18000)
    result = parse_operation("j'ai vendu 6 sacs de riz", [priced_rice])
    assert result["type"] == "sale"
    assert result["quantity"] == "6"
    assert result["unit_price"] == 25000
    assert result["total"] == 150000
    assert not result["ambiguities"]


def test_vigie_matches_customer_installment_to_open_sale_without_saving(database, monkeypatch):
    db = database()
    user = Profile(id=uuid.uuid4(), role=Role.merchant)
    workspace_type = WorkspaceType(code="business", label="Commerce", enabled=True)
    workspace = Workspace(id=uuid.uuid4(), workspace_type="business", name="Épicerie",
        owner_user_id=user.id, created_by=user.id)
    db.add_all([user, workspace_type, workspace]); db.flush()
    product = Product(id=uuid.uuid4(), user_id=user.id, workspace_id=workspace.id,
        created_by=user.id, name="Riz", unit="sac", purchase_price=18000,
        average_cost=18000, retail_price=25000, stock_quantity=1)
    sale = Sale(id=uuid.uuid4(), user_id=user.id, workspace_id=workspace.id,
        created_by=user.id, operation_id=uuid.uuid4(), customer_name="Aminata",
        total_amount=150000, amount_paid=50000, payment_method=PaymentMethod.cash)
    db.add_all([product, sale]); db.flush()
    db.add(SaleItem(workspace_id=workspace.id, created_by=user.id, sale_id=sale.id,
        product_id=product.id, product_name="Riz", quantity=6, unit_price=25000, unit_cost=18000))
    db.commit()
    context = WorkspaceContext(id=workspace.id, owner_user_id=user.id, role="owner",
        is_owner=True, permissions=frozenset())
    monkeypatch.setattr("app.assistant_routes.require_feature", lambda *args, **kwargs: None)
    monkeypatch.setattr("app.assistant_routes.require_workspace_permission", lambda *args, **kwargs: None)

    parsed = parse_text(AssistantParseRequest(text="Aminata a payé le reste de sa dette"),
        user, context, db, LocalRulesProvider())
    proposal = parsed["proposal"]
    assert parsed["saved"] is False
    assert proposal["type"] == "sale_payment"
    assert proposal["sale_id"] == str(sale.id)
    assert proposal["balance_due"] == 100000
    assert proposal["amount_paid"] == 100000
    assert db.get(Sale, sale.id).amount_paid == 50000
    db.close()


def test_vigie_understands_french_debt_settlement_and_waits_for_confirmation(database, monkeypatch):
    db = database()
    user = Profile(id=uuid.uuid4(), role=Role.merchant)
    workspace_type = WorkspaceType(code="business", label="Commerce", enabled=True)
    workspace = Workspace(id=uuid.uuid4(), workspace_type="business", name="Épicerie",
        owner_user_id=user.id, created_by=user.id)
    db.add_all([user, workspace_type, workspace]); db.flush()
    product = Product(id=uuid.uuid4(), user_id=user.id, workspace_id=workspace.id,
        created_by=user.id, name="Riz", unit="sac", purchase_price=18000,
        average_cost=18000, retail_price=25000, stock_quantity=0)
    sale = Sale(id=uuid.uuid4(), user_id=user.id, workspace_id=workspace.id,
        created_by=user.id, operation_id=uuid.uuid4(), customer_name="Aminata",
        total_amount=150000, amount_paid=100000, payment_method=PaymentMethod.cash)
    db.add_all([product, sale]); db.flush()
    db.add(SaleItem(workspace_id=workspace.id, created_by=user.id, sale_id=sale.id,
        product_id=product.id, product_name="Riz", quantity=6, unit_price=25000, unit_cost=18000))
    db.commit()
    context = WorkspaceContext(id=workspace.id, owner_user_id=user.id, role="owner",
        is_owner=True, permissions=frozenset())
    monkeypatch.setattr("app.assistant_routes.require_feature", lambda *args, **kwargs: None)
    monkeypatch.setattr("app.assistant_routes.require_workspace_permission", lambda *args, **kwargs: None)

    parsed = parse_text(AssistantParseRequest(text=(
        "Le client qui avait pris 6 sacs de riz et qui me devait 50 000 FCFA "
        "vient de régler sa dette.")), user, context, db, LocalRulesProvider())

    proposal = parsed["proposal"]
    assert parsed["saved"] is False
    assert proposal["type"] == "sale_payment"
    assert proposal["sale_id"] == str(sale.id)
    assert proposal["customer_name"] == "Aminata"
    assert proposal["balance_due"] == 50000
    assert proposal["amount_paid"] == 50000
    assert db.get(Sale, sale.id).amount_paid == 100000

    confirmation = AssistantConfirmRequest.model_validate({
        "operation_type": "sale_payment",
        "sale_payment": {
            "sale_id": str(proposal["sale_id"]),
            "operation_id": str(uuid.uuid4()),
            "amount": proposal["amount_paid"],
            "payment_method": "cash",
            "note": "Règlement confirmé par le commerçant",
        },
    })
    saved = confirm_operation(confirmation, user, context, db)
    assert saved["type"] == "sale_payment"
    assert saved["result"].balance_due == 0
    assert db.get(Sale, sale.id).amount_paid == 150000
    assert db.query(SalePayment).filter_by(sale_id=sale.id).count() == 1

    replayed = confirm_operation(confirmation, user, context, db)
    assert replayed["result"].balance_due == 0
    assert db.get(Sale, sale.id).amount_paid == 150000
    assert db.query(SalePayment).filter_by(sale_id=sale.id).count() == 1
    db.close()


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


def test_sale_with_paid_amount_stays_a_sale_and_uses_quoted_price():
    result = parse_operation(
        "j'ai vendu 2 sacs de riz à 15 000 et payé 10 000", [RICE])
    assert result["type"] == "sale"
    assert result["quantity"] == "2"
    assert result["unit_price"] == 15000
    assert result["total"] == 30000


def test_sentence_with_sale_and_purchase_is_flagged_as_ambiguous():
    result = parse_operation(
        "j'ai vendu un sac de riz puis acheté un carton de savon", [RICE, SOAP])
    assert result["type"] == "unknown"
    assert any("vente et un achat" in issue for issue in result["ambiguities"])


def test_non_divisible_total_is_reported_as_ambiguous():
    result = parse_operation(
        "j'ai vendu 2 sacs de riz pour 25 001 au total", [RICE])
    assert result["total"] == 25001
    assert result["unit_price"] is None
    assert any("ne se répartit pas exactement" in issue for issue in result["ambiguities"])


@pytest.mark.parametrize(
    "phrase,expected_delta",
    [
        ("ajoute 5 sacs de riz au stock", "5"),
        ("j'ai reçu trois sacs de riz en stock", "3"),
        ("retire 2 sacs de riz du stock", "-2"),
        ("j'ai perdu un sac de riz", "-1"),
    ],
)
def test_vigie_parses_stock_movements_without_inventing_costs(phrase, expected_delta):
    result = parse_operation(phrase, [RICE])
    assert result["type"] == "stock_adjust"
    assert result["product_id"] == str(RICE.id)
    assert result["quantity"] == expected_delta
    assert result["unit_price"] is None
    assert result["total"] is None
    assert not result["ambiguities"]


def test_received_money_is_not_misclassified_as_a_stock_movement():
    result = parse_operation("j'ai reçu 5000 pour le transport", [RICE])
    assert result["type"] == "unknown"
    assert result["product_id"] is None


def test_purchase_still_records_cost_instead_of_plain_stock_adjustment():
    result = parse_operation("j'ai acheté 4 cartons de savon à 2500", [SOAP])
    assert result["type"] == "purchase"
    assert result["quantity"] == "4"
    assert result["unit_price"] == 2500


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


def test_vigie_stock_confirmation_handlers_persist_only_the_stock_movement(database):
    db = database()
    user = Profile(id=uuid.uuid4(), role=Role.merchant)
    workspace_id = uuid.uuid4()
    workspace = WorkspaceType(code="business", label="Commerce", enabled=True)
    business = Workspace(id=workspace_id, workspace_type="business", name="Épicerie test",
        owner_user_id=user.id, created_by=user.id)
    db.add_all([user, workspace, business])
    db.commit()
    context = WorkspaceContext(
        id=workspace_id, owner_user_id=user.id, role="owner", is_owner=True,
        permissions=frozenset(),
    )
    product = create_product(ProductCreate(name="riz", unit="sac", purchase_price=10000,
        retail_price=15000, stock_quantity=5), user, context, db)

    parsed = parse_text(AssistantParseRequest(text="ajoute 3 sacs de riz au stock"),
        user, context, db, LocalRulesProvider())
    assert parsed["saved"] is False
    assert parsed["proposal"].type == "stock_adjust"
    assert db.get(Product, product.id).stock_quantity == Decimal("5.000")

    confirmation_payload = AssistantConfirmRequest.model_validate({
        "operation_type": "stock_adjust",
        "stock_adjustment": {
            "product_id": str(product.id),
            "operation_id": str(uuid.uuid4()),
            "quantity_delta": "3",
            "note": "Ajout de stock par VIGIE",
        },
    })
    confirmation = confirm_operation(confirmation_payload, user, context, db)
    assert confirmation["type"] == "stock_adjust"
    assert db.get(Product, product.id).stock_quantity == Decimal("8.000")
    assert db.query(Purchase).count() == 0
    db.close()


def test_api_vigie_stock_entry_saves_only_after_confirmation(client, database):
    product = client.post("/api/v1/products", json={"name": "riz", "unit": "sac",
        "purchase_price": 10000, "retail_price": 15000, "stock_quantity": 5}).json()
    parsed = client.post("/api/v1/assistant/parse", json={
        "text": "ajoute 3 sacs de riz au stock"})
    assert parsed.status_code == 200
    assert parsed.json()["proposal"]["type"] == "stock_adjust"
    assert parsed.json()["saved"] is False
    assert client.get("/api/v1/products").json()[0]["stock_quantity"] == "5.000"

    confirmation = client.post("/api/v1/assistant/confirm", json={
        "operation_type": "stock_adjust",
        "stock_adjustment": {
            "product_id": product["id"],
            "operation_id": str(uuid.uuid4()),
            "quantity_delta": "3",
            "note": "Ajout de stock par VIGIE",
        },
    })
    assert confirmation.status_code == 200
    assert confirmation.json()["type"] == "stock_adjust"
    assert client.get("/api/v1/products").json()[0]["stock_quantity"] == "8.000"
    db = database()
    assert db.query(Purchase).count() == 0
    db.close()


def test_api_confirmation_enforces_assistant_plan_feature(client, database):
    now = datetime.now(timezone.utc)
    db = database()
    db.add(SubscriptionPlan(code="basic", label="Basique", monthly_price=3000,
        max_products=25, max_operations_month=150, max_open_credits=15,
        history_days=3650, voice_minutes=60,
        features={"daily_summary": True, "vigie_text": False}, active=True))
    db.add(Subscription(user_id=client.current_user.id, plan_code="basic",
        status=SubscriptionStatus.active, started_at=now,
        expires_at=now + timedelta(days=30), grace_days=7))
    db.commit()
    db.close()

    response = client.post("/api/v1/assistant/confirm", json={
        "operation_type": "expense",
        # A client cannot grant itself a feature by sending forged entitlement data.
        "features": {"vigie_text": True},
        "expense": {"operation_id": str(uuid.uuid4()), "label": "Transport", "amount": 500},
    })
    assert response.status_code == 403
    assert response.json()["detail"]["code"] == "plan_required"
