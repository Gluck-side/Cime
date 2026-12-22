import uuid
from types import SimpleNamespace

from app.assistant_orders import parse_order_request
from app.schemas import AssistantConfirmRequest, AssistantParseRequest, AssistantParseResponse


RICE = SimpleNamespace(id=uuid.uuid4(), name="riz", unit="sac",
                       purchase_price=10000, retail_price=15000)
SOAP = SimpleNamespace(id=uuid.uuid4(), name="savon", unit="carton",
                       purchase_price=2500, retail_price=3500)


def test_vigie_extracts_customer_order_into_customer_orders_fields():
    result = parse_order_request(
        "Commande client pour Aïcha 3 sacs de riz à 12 000 livraison demain",
        [RICE, SOAP])

    assert result is not None
    assert result["type"] == "customer_order"
    assert result["customer_name"] == "Aïcha"
    assert result["product_id"] == str(RICE.id)
    assert result["quantity"] == "3"
    assert result["unit_price"] == 12000
    assert result["total"] == 36000
    assert result["expected_delivery_at"] is not None


def test_vigie_extracts_supplier_order_and_optional_deposit():
    result = parse_order_request(
        "Commande fournisseur chez Oumar 5 cartons de savon à 2 500 acompte 5 000",
        [RICE, SOAP])

    assert result is not None
    assert result["type"] == "supplier_order"
    assert result["supplier_name"] == "Oumar"
    assert result["product_id"] == str(SOAP.id)
    assert result["quantity"] == "5"
    assert result["unit_price"] == 2500
    assert result["deposit_amount"] == 5000


def test_vigie_asks_for_missing_customer_order_information():
    result = parse_order_request("Je veux enregistrer une commande client", [RICE])

    assert result is not None
    assert result["type"] == "unknown"
    assert "nom du client" in result["question"]
    assert "produit du catalogue" in result["question"]
    assert "quantité" in result["question"]


def test_order_proposal_response_and_confirmation_schema_are_supported():
    proposal = parse_order_request(
        "Commande client pour Aïcha 3 sacs de riz à 12 000 livraison demain",
        [RICE],
    )
    response = AssistantParseResponse.model_validate({
        "response_kind": "action_proposal",
        "requires_confirmation": True,
        "proposal": proposal,
        "saved": False,
        "message": "Vérifiez la commande proposée. Rien n’a été enregistré.",
        "assistant": {"name": "VIGIE", "provider": "local_rules", "external": False},
    })
    assert response.proposal.type == "customer_order"
    assert response.requires_confirmation is True
    assert response.saved is False

    confirmation = AssistantConfirmRequest.model_validate({
        "operation_type": "customer_order",
        "customer_order": {
            "operation_id": str(uuid.uuid4()),
            "customer_name": proposal["customer_name"],
            "expected_delivery_at": proposal["expected_delivery_at"],
            "deposit_amount": proposal["deposit_amount"],
            "items": [{
                "product_id": proposal["product_id"],
                "quantity": proposal["quantity"],
                "unit_price": proposal["unit_price"],
            }],
        },
    })
    assert confirmation.customer_order.customer_name == "Aïcha"


def test_vigie_completes_customer_order_from_separate_name_and_price_replies():
    result = parse_order_request(
        "Et quelqu’un a commandé 5 poulets, il doit livrer demain. "
        "Monsieur Ouedraogo. Le prix des poulets, c'est 3000. "
        "Nom: Mr ouédraogo",
        [SimpleNamespace(id=uuid.uuid4(), name="poulet", unit="unité",
                         purchase_price=2200, retail_price=3000)],
    )

    assert result is not None
    assert result["type"] == "customer_order"
    assert result["customer_name"] == "Ouedraogo"
    assert result["quantity"] == "5"
    assert result["unit_price"] == 3000
    assert result["total"] == 15000
    assert result["expected_delivery_at"] is not None
