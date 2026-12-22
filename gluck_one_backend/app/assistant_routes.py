import re
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.assistant_provider import LocalRulesProvider, get_vigie_provider
from app.auth import CurrentProfile
from app.assistant import extract_numbers, normalize
from app.assistant_orders import parse_order_request
from app.db import get_db
from app.models import Product, Sale, SaleItem
from app.routers import (adjust_stock, create_customer_order, create_expense,
                         create_purchase, create_sale, create_supplier_order,
                         record_sale_payment)
from app.schemas import (AssistantConfirmRequest, AssistantParseRequest,
                         AssistantParseResponse)
from app.workspace_routes import ActiveWorkspace, require_workspace_permission
from app.vigie_quota import finish_external_text, reserve_external_text

router = APIRouter(prefix="/api/v1/assistant", tags=["assistant VIGIE"])


@router.post("/parse", response_model=AssistantParseResponse)
def parse_text(payload: AssistantParseRequest, profile: CurrentProfile, workspace: ActiveWorkspace,
               db: Session = Depends(get_db)):
    require_workspace_permission(workspace, "products.read")
    # Keep multi-turn order requests on the deterministic server path. The
    # app sends its recent user turns so a short answer (for example a name)
    # can complete the draft without the model inventing business values.
    order_context = "\n".join([
        *(turn.content for turn in payload.history if turn.role == "user"),
        payload.text,
    ])[-6000:]
    if re.search(r"\b(?:commande|commander|command[eé])\b", normalize(order_context)):
        order_products = list(db.scalars(select(Product).where(
            Product.workspace_id == workspace.id,
            Product.archived.is_(False))).all())
        order = parse_order_request(order_context, order_products)
        if order is not None:
            # Ask the configured cloud model first while its quota is available.
            # Keep the deterministic parser authoritative for order fields and
            # confirmation; the model only handles conversational clarification.
            reservation = reserve_external_text(workspace.id, db)
            provider = (get_vigie_provider(reservation.provider, reservation.model)
                        if reservation.event_id is not None else LocalRulesProvider())
            cloud_reply = None
            if provider.external:
                try:
                    cloud_reply = provider.chat(order_context, [
                        turn.model_dump() for turn in payload.history
                    ])
                    finish_external_text(reservation.event_id, succeeded=True, db=db)
                except Exception:
                    finish_external_text(reservation.event_id, succeeded=False, db=db)
                    provider = LocalRulesProvider()
            if order["type"] == "unknown":
                question = order.get("question", "Précisez les détails de la commande.")
                reply = cloud_reply or question
                proposal = {
                    "type": "unknown", "product_id": None, "product": None,
                    "quantity": "1", "unit": None, "unit_price": None,
                    "total": None, "amount_paid": None,
                    "customer_name": None, "supplier_name": None,
                    "expected_delivery_at": None, "deposit_amount": None,
                    "confidence": 0.35, "ambiguities": [question],
                    "clarification": question,
                }
                return {"response_kind": "conversation",
                    "requires_confirmation": False, "proposal": proposal,
                    "saved": False, "message": reply, "reply": reply,
                    "assistant": {"name": "VIGIE", "provider": provider.provider_id,
                                  "external": provider.external}}
            order["clarification"] = None
            return {"response_kind": "action_proposal",
                "requires_confirmation": True, "proposal": order, "saved": False,
                "message": "Vérifiez la commande proposée. Rien n’a été enregistré.",
                "assistant": {"name": "VIGIE", "provider": provider.provider_id,
                              "external": provider.external}}
    # Accent-insensitive matching matters for dictated French ("régler sa
    # dette"). Keep this deterministic/local: no external assistant call is
    # needed to propose a customer payment.
    normalized = normalize(payload.text)
    payment_match = re.search(
        r"\b(?:pay(?:e|er)|regl(?:e|er)|vers(?:e|er)|encaiss(?:e|er)|"
        r"rec(?:u|oit|evoir))\b", normalized)
    payment_intent = (payment_match is not None and re.search(
        r"\b(?:client|reste|dette|doit|devait|credit|solde)\b", normalized) is not None)
    if payment_intent:
        open_sales = list(db.scalars(select(Sale).where(
            Sale.workspace_id == workspace.id,
            Sale.amount_paid < Sale.total_amount
        ).order_by(Sale.occurred_at.desc()).limit(100)).all())
        candidates = []
        for sale in open_sales:
            items = list(db.scalars(select(SaleItem).where(
                SaleItem.sale_id == sale.id)).all())
            products_text = ", ".join(dict.fromkeys(item.product_name for item in items))
            item_details = [{
                "product_name": item.product_name,
                "quantity": str(item.quantity),
            } for item in items]
            candidates.append({
                "sale_id": str(sale.id), "customer_name": sale.customer_name,
                "products": products_text, "total": sale.total_amount,
                "amount_paid": sale.amount_paid,
                "balance_due": sale.total_amount-sale.amount_paid,
                "items": item_details,
                "occurred_at": sale.occurred_at.isoformat(),
            })
        # A customer name, product name and (when the utterance gives a unit
        # count) line quantity narrow the list. A balance amount before the
        # payment verb, as in "il me devait 50 000 et vient de régler sa
        # dette", can also identify the exact open sale.
        matched_candidates = []
        numbers = extract_numbers(payload.text)
        quantity_numbers = {value for _, _, value in numbers if value <= 1000}
        unit_mentioned = re.search(
            r"\b(?:sac|carton|kg|kilo|bidon|bouteille|unite|piece|boite)s?\b", normalized)
        for candidate in candidates:
            customer_match = bool(candidate["customer_name"] and
                normalize(candidate["customer_name"]) in normalized)
            product_match = any(normalize(name).strip() in normalized
                for name in candidate["products"].split(", ") if name)
            quantity_match = bool(unit_mentioned and any(
                Decimal(detail["quantity"]) in quantity_numbers
                for detail in candidate["items"]))
            if customer_match or product_match or quantity_match:
                matched_candidates.append(candidate)

        balance_numbers = {int(value) for start, _, value in numbers
            if payment_match and start < payment_match.start() and value == int(value)}
        debt_wording = re.search(r"\b(?:dette|solde|reste|devait)\b", normalized) is not None
        balance_matches = [candidate for candidate in matched_candidates or candidates
            if candidate["balance_due"] in balance_numbers]
        if balance_matches:
            matched_candidates = balance_matches
        if len(matched_candidates) == 1:
            candidates = matched_candidates
        elif not matched_candidates and len(candidates) == 1:
            pass
        else:
            candidates = matched_candidates or candidates

        paid_amount = next((int(value) for start, _, value in numbers
            if payment_match and start > payment_match.end() and value == int(value)), None)
        ambiguities = []
        sale_id = None
        customer_name = None
        balance = None
        if len(candidates) == 1:
            candidate = candidates[0]
            sale_id = candidate["sale_id"]
            customer_name = candidate["customer_name"]
            balance = candidate["balance_due"]
            # If the utterance says the customer owed a stated amount and has
            # now settled that debt, accept that amount only when it exactly
            # matches the selected sale's current balance. Otherwise ask the
            # merchant to enter the amount in the confirmation card.
            if paid_amount is None and debt_wording and balance in balance_numbers:
                paid_amount = balance
            if paid_amount is None and "reste" in normalized:
                paid_amount = balance
            if paid_amount is None:
                ambiguities.append("Précisez le montant reçu; le solde complet est affiché dans la proposition.")
            elif paid_amount > balance:
                ambiguities.append("Le montant annoncé dépasse le solde dû; vérifiez le règlement.")
        elif candidates:
            ambiguities.append("Plusieurs ventes restent à régler; choisissez le bon client et la bonne vente.")
        else:
            ambiguities.append("Aucune vente avec un solde restant n’a été trouvée dans cet espace.")
        proposal = {
            "type": "sale_payment", "product_id": None,
            "product": candidates[0]["products"] if len(candidates) == 1 else None,
            "quantity": "1", "unit": None, "unit_price": None,
            "total": candidates[0]["total"] if len(candidates) == 1 else None,
            "amount_paid": paid_amount, "sale_id": sale_id,
            "customer_name": customer_name, "balance_due": balance,
            "candidates": candidates[:20], "confidence": 0.9 if sale_id and not ambiguities else 0.55,
            "ambiguities": ambiguities,
        }
        return {"proposal": proposal, "saved": False,
            "message": "Vérifiez le client, le solde et le montant reçu. Rien n’a été enregistré.",
            "assistant": {"name": "VIGIE", "provider": "local_rules", "external": False}}
    products = list(db.scalars(select(Product).where(Product.workspace_id == workspace.id,
        Product.archived.is_(False))).all())
    local_provider = LocalRulesProvider()
    local_proposal = local_provider.propose(payload.text, products)
    has_multi_operation_warning = any(
        "vente et un achat" in item or "entrée et une sortie" in item
        for item in local_proposal.ambiguities
    )
    if local_proposal.type == "unknown" and not has_multi_operation_warning:
        reservation = reserve_external_text(workspace.id, db)
        provider = (get_vigie_provider(reservation.provider, reservation.model)
                    if reservation.event_id is not None else LocalRulesProvider())
        chat_text = payload.text
        chat_history = [turn.model_dump() for turn in payload.history]
        if provider.external:
            customer_names = db.scalars(select(Sale.customer_name).where(
                Sale.workspace_id == workspace.id,
                Sale.customer_name.is_not(None),
            ).distinct()).all()
            for customer_name in sorted((name for name in customer_names if name),
                                        key=len, reverse=True):
                chat_text = re.sub(rf"(?<!\w){re.escape(customer_name)}(?!\w)",
                    "[client]", chat_text, flags=re.IGNORECASE)
                for turn in chat_history:
                    turn["content"] = re.sub(
                        rf"(?<!\w){re.escape(customer_name)}(?!\w)", "[client]",
                        turn["content"], flags=re.IGNORECASE)
            chat_text = re.sub(r"\b[^\s@]+@[^\s@]+\.[^\s@]+\b", "[contact]", chat_text)
            for turn in chat_history:
                turn["content"] = re.sub(
                    r"\b[^\s@]+@[^\s@]+\.[^\s@]+\b", "[contact]", turn["content"])
        try:
            reply = provider.chat(chat_text, chat_history)
            response_provider = provider
            finish_external_text(reservation.event_id, succeeded=True, db=db)
        except Exception:
            finish_external_text(reservation.event_id, succeeded=False, db=db)
            response_provider = local_provider
            reply = ("Le moteur IA est indisponible. " +
                     response_provider.chat(payload.text, payload.history))
        if reservation.blocked_reason and response_provider.provider_id == "local_rules":
            reply = f"{reservation.blocked_reason} {reply}"
        return {"response_kind": "conversation", "requires_confirmation": False,
            "proposal": local_proposal, "saved": False, "message": reply, "reply": reply,
            "assistant": {"name": "VIGIE", "provider": response_provider.provider_id,
                          "external": response_provider.external}}

    reservation = reserve_external_text(workspace.id, db)
    provider = (get_vigie_provider(reservation.provider, reservation.model)
                if reservation.event_id is not None else LocalRulesProvider())
    provider_message = reservation.blocked_reason or "Vérifiez la proposition. Rien n’a été enregistré."
    provider_text = payload.text
    if provider.external:
        # Keep known customer names and e-mail addresses out of the third-party request.
        # The payment/debt flow above is always handled locally.
        customer_names = db.scalars(select(Sale.customer_name).where(
            Sale.workspace_id == workspace.id,
            Sale.customer_name.is_not(None),
        ).distinct()).all()
        for customer_name in sorted((name for name in customer_names if name),
                                    key=len, reverse=True):
            provider_text = re.sub(
                rf"(?<!\w){re.escape(customer_name)}(?!\w)", "[client]",
                provider_text, flags=re.IGNORECASE)
        provider_text = re.sub(r"\b[^\s@]+@[^\s@]+\.[^\s@]+\b", "[contact]", provider_text)
    try:
        proposal = provider.propose(provider_text, products)
        finish_external_text(reservation.event_id, succeeded=True, db=db)
    except Exception:
        finish_external_text(reservation.event_id, succeeded=False, db=db)
        # Preserve VIGIE availability without hiding that the cloud provider
        # could not be used. No prompt or provider response is written to logs.
        provider = LocalRulesProvider()
        proposal = provider.propose(payload.text, products)
        provider_message = (
            "Le moteur IA est indisponible; VIGIE a préparé une proposition avec "
            "les règles locales. Rien n’a été enregistré. Vérifiez-la avant confirmation."
        )
    product_ids = {str(product.id) for product in products}
    if proposal.product_id is not None and proposal.product_id not in product_ids:
        proposal = proposal.model_copy(update={
            "product_id": None,
            "ambiguities": [*proposal.ambiguities,
                            "Le produit proposé doit être choisi dans votre catalogue."],
        })
    return {"response_kind": "action_proposal", "requires_confirmation": True,
            "proposal": proposal, "saved": False,
            "message": provider_message,
            "assistant": {"name": "VIGIE", "provider": provider.provider_id,
                          "external": provider.external}}


@router.post("/confirm")
def confirm_operation(payload: AssistantConfirmRequest, profile: CurrentProfile,
                      workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    if payload.sale:
        return {"type": "sale", "result": create_sale(payload.sale, profile, workspace, db)}
    if payload.purchase:
        return {"type": "purchase", "result": create_purchase(payload.purchase, profile, workspace, db)}
    if payload.expense:
        return {"type": "expense", "result": create_expense(payload.expense, profile, workspace, db)}
    if payload.stock_adjustment:
        adjustment = payload.stock_adjustment
        result = adjust_stock(adjustment.product_id, adjustment, profile, workspace, db)
        return {"type": "stock_adjust", "result": result}
    if payload.sale_payment:
        payment = payload.sale_payment
        return {"type": "sale_payment", "result": record_sale_payment(
            payment.sale_id, payment, profile, workspace, db)}
    if payload.customer_order:
        return {"type": "customer_order", "result": create_customer_order(
            payload.customer_order, profile, workspace, db)}
    if payload.supplier_order:
        return {"type": "supplier_order", "result": create_supplier_order(
            payload.supplier_order, profile, workspace, db)}
    raise HTTPException(422, "Aucune opération à confirmer.")

