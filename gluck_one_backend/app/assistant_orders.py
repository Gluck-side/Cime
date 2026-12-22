"""Deterministic extraction of one customer or supplier order for VIGIE."""

from __future__ import annotations

import re
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from typing import Sequence

from app.assistant import extract_numbers, normalize


def _party_name(text: str, kind: str) -> str | None:
    markers = (r"(?:client(?:e)?(?:\s+(?:nomm[eé]|appel[eé]e?))?|pour|au nom de|"
               r"nom(?:\s+du\s+client)?\s*[:=]|je\s+m['’]appelle|"
               r"monsieur|madame|mr\.?|mme\.?)" if kind == "customer_order" else
               r"(?:fournisseur(?:e)?|chez|aupr[eè]s de(?:\s+le)?)")
    match = re.search(markers + r"\s+([A-Za-zÀ-ÖØ-öø-ÿ][A-Za-zÀ-ÖØ-öø-ÿ'’ -]{0,55})", text, re.I)
    if not match:
        return None
    value = re.split(r"[,;.!?]|\b(?:avec|qui|et|commande|livraison|acompte)\b|\d",
                     match.group(1), maxsplit=1, flags=re.I)[0].strip(" -'’")
    value = re.sub(r"^(?:chez|pour|client(?:e)?|fournisseur(?:e)?)\s+", "", value,
                   flags=re.I).strip(" -'’")
    value = re.sub(r"^(?:monsieur|madame|mr\.?|mme\.?)\s+", "", value,
                   flags=re.I).strip(" -'’")
    ignored = {"un", "une", "des", "du", "la", "le", "client", "fournisseur"}
    return None if not value or normalize(value) in ignored else value[:120]


def _expected_delivery(text: str) -> datetime | None:
    normalized = normalize(text)
    now = datetime.now(timezone.utc)
    if "apres demain" in normalized:
        return now + timedelta(days=2)
    if "demain" in normalized:
        return now + timedelta(days=1)
    iso = re.search(r"\b(20\d{2}-\d{2}-\d{2})\b", text)
    if iso:
        try:
            return datetime.fromisoformat(iso.group(1)).replace(tzinfo=timezone.utc)
        except ValueError:
            return None
    dmy = re.search(r"\b(\d{1,2})[/-](\d{1,2})[/-](20\d{2})\b", text)
    if dmy:
        try:
            return datetime(int(dmy.group(3)), int(dmy.group(2)), int(dmy.group(1)), tzinfo=timezone.utc)
        except ValueError:
            return None
    return None


def parse_order_request(text: str, products: Sequence[object]) -> dict | None:
    """Return a proposal or a focused question when text expresses an order."""
    normalized = normalize(text)
    if not re.search(r"\b(?:commande|commander|commande[eé]s?|command[eé])\b", normalized):
        return None
    supplier = bool(re.search(r"\b(?:fournisseur|approvisionnement|grossiste|chez)\b", normalized))
    customer = bool(re.search(r"\b(?:client|cliente|pour quelqu|commande client)\b", normalized))
    someone_ordered = bool(re.search(
        r"\bquelqu[\s']+un\s+(?:a\s+)?commande\b", normalized))
    # In everyday phrasing, "quelqu'un a commandé ..." clearly refers to a
    # customer order even when the speaker has not yet provided a customer name.
    customer = customer or (someone_ordered and not supplier)
    if supplier == customer:
        question = ("S’agit-il d’une commande passée à un fournisseur ou d’une commande reçue d’un client ?"
                    if supplier else "Précisez si la commande est destinée à un client ou passée à un fournisseur.")
        return {"type": "unknown", "question": question}

    kind = "supplier_order" if supplier else "customer_order"
    party = _party_name(text, kind)
    matches = [product for product in products
               if normalize(getattr(product, "name", "")).strip()
               and normalize(getattr(product, "name", "")).strip() in normalized]
    numbers = extract_numbers(text)
    product_pos = normalized.find(normalize(getattr(matches[0], "name", ""))) if len(matches) == 1 else -1
    quantity_context = re.search(
        r"\b(?:sac|carton|kg|kilo|bidon|bouteille|unite|piece|boite|quantite)s?\b",
        normalized) is not None
    quantity_rows = [row for row in numbers if quantity_context and row[2] <= Decimal("1000") and
                     (product_pos < 0 or row[0] < product_pos)]
    if not quantity_rows and someone_ordered and product_pos >= 0:
        quantity_rows = [row for row in numbers
                         if row[2] <= Decimal("1000") and row[0] < product_pos]
    quantity = quantity_rows[-1][2] if quantity_rows else None
    if quantity is None and quantity_context and len(numbers) == 1 and numbers[0][2] <= Decimal("1000"):
        quantity = numbers[0][2]

    deposit_marker = re.search(r"\bacompte\b", normalized)
    price_rows = [row for row in numbers if row[2] > Decimal("1000") and
                  (product_pos < 0 or row[0] > product_pos) and
                  (deposit_marker is None or row[0] < deposit_marker.start())]
    unit_price = int(price_rows[-1][2]) if price_rows else None
    if unit_price is None and len(matches) == 1:
        catalog_price = (getattr(matches[0], "purchase_price", 0) if supplier
                         else getattr(matches[0], "retail_price", 0))
        unit_price = int(catalog_price) if catalog_price else None
    deposit_match = re.search(r"\bacompte\D{0,20}(\d[\d\s.,]*)", normalized)
    deposit = None
    if deposit_match:
        deposit_numbers = extract_numbers(deposit_match.group(1))
        if deposit_numbers:
            deposit = int(deposit_numbers[0][2])
    expected = _expected_delivery(text)
    questions: list[str] = []
    if not party:
        questions.append("Quel est le nom du fournisseur ?" if supplier else
                         "Quel est le nom du client qui a passé la commande ?"
                         if someone_ordered else "Quel est le nom du client ?")
    if not matches:
        questions.append("Quel produit du catalogue faut-il commander ?")
    elif len(matches) > 1:
        questions.append("Quel produit du catalogue faut-il commander ? Plusieurs fiches correspondent.")
    if quantity is None or quantity <= 0:
        questions.append("Quelle quantité faut-il commander ?")
    if unit_price is None or unit_price <= 0:
        questions.append("Quel est le prix unitaire prévu en FCFA ?")

    if questions:
        return {"type": "unknown", "question": " ".join(questions),
                "order_type": kind}
    product = matches[0]
    return {
        "type": kind,
        "product_id": str(product.id),
        "product": product.name,
        "quantity": str(quantity),
        "unit": product.unit,
        "unit_price": unit_price,
        "total": int(quantity * unit_price),
        "amount_paid": deposit or 0,
        "customer_name": party if not supplier else None,
        "supplier_name": party if supplier else None,
        "expected_delivery_at": expected.isoformat() if expected else None,
        "deposit_amount": deposit or 0,
        "confidence": 0.8,
        "ambiguities": [],
    }
