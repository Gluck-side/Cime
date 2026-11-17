import re
import unicodedata
from decimal import Decimal, InvalidOperation
from difflib import SequenceMatcher


UNITS = {"zero": 0, "un": 1, "une": 1, "deux": 2, "trois": 3, "quatre": 4,
         "cinq": 5, "six": 6, "sept": 7, "huit": 8, "neuf": 9,
         "dix": 10, "onze": 11, "douze": 12, "treize": 13, "quatorze": 14,
         "quinze": 15, "seize": 16, "vingt": 20, "trente": 30,
         "quarante": 40, "cinquante": 50, "soixante": 60}
NUMBER_WORDS = set(UNITS) | {"cent", "cents", "mille", "million", "millions", "et"}
IGNORED_PRODUCT_WORDS = {"je", "j'ai", "ai", "vendu", "vends", "vente", "achete", "achat",
    "depense", "depense", "pour", "a", "au", "total", "franc", "francs", "fcfa", "de", "du",
    "des", "la", "le", "les", "un", "une", "l'un", "l'unite", "unite", "unites",
    "piece", "pieces", "carton", "cartons", "sac", "sacs", "bidon", "bidons",
    "bouteille", "bouteilles", "litre", "litres", "litre(s)", "kg", "kilo", "kilos",
    "boite", "boites", "d", "chacun", "chacune", "environ", "approvisionne",
    "stock", "mettre", "mis", "en", "ou", "tout", "simplement", "u", "il", "me",
    "doit", "credit", "ajoute", "ajouter", "ajout", "ajoutee", "met", "mets",
    "recu", "recois",
    "entree", "sortie", "sorti", "sors", "retire", "retirer", "enleve",
    "diminue", "perdu", "perte", "casse", "brise", "inventaire", "quantite"}


def normalize(text: str) -> str:
    text = unicodedata.normalize("NFKD", text.lower())
    text = "".join(ch for ch in text if not unicodedata.combining(ch))
    return re.sub(r"[^a-z0-9.,\s'-]", " ", text).replace("’", "'")


def parse_number_words(words: list[str]) -> int:
    total = current = 0
    for word in words:
        if word == "et":
            continue
        if word in UNITS:
            value = UNITS[word]
            if word == "vingt" and current == 4:
                current = 80
            else:
                current += value
        elif word in {"cent", "cents"}:
            current = max(1, current) * 100
        elif word == "mille":
            total += max(1, current) * 1000
            current = 0
        elif word in {"million", "millions"}:
            total += max(1, current) * 1_000_000
            current = 0
    return total + current


def extract_numbers(text: str) -> list[tuple[int, int, Decimal]]:
    normalized = normalize(text)
    spans: list[tuple[int, int, Decimal]] = []
    pattern = re.compile(r"(?<!\w)\d+(?:[ \u00a0]\d{3})*(?:[,.]\d+)?(?!\w)")
    for match in pattern.finditer(normalized):
        raw = match.group(0).strip()
        compact = raw.replace(" ", "")
        if "," in compact and len(compact.rsplit(",", 1)[1]) == 3:
            compact = compact.replace(",", "")
        else:
            compact = compact.replace(",", ".")
        if compact.count(".") > 1:
            compact = compact.replace(".", "")
        try:
            spans.append((match.start(), match.end(), Decimal(compact)))
        except InvalidOperation:
            continue
    occupied = [(start, end) for start, end, _ in spans]
    tokens = list(re.finditer(r"[a-z]+(?:'[a-z]+)?", normalized))
    index = 0
    while index < len(tokens):
        token = tokens[index]
        if any(token.start() < end and token.end() > start for start, end in occupied):
            index += 1
            continue
        word = token.group(0).replace("-", " ")
        parts = word.split()
        if parts[0] not in NUMBER_WORDS or parts[0] == "et":
            index += 1
            continue
        run = [parts[0]]
        end = token.end()
        cursor = index + 1
        while cursor < len(tokens):
            next_word = tokens[cursor].group(0)
            if next_word not in NUMBER_WORDS:
                break
            run.append(next_word)
            end = tokens[cursor].end()
            cursor += 1
        spans.append((token.start(), end, Decimal(parse_number_words(run))))
        index = cursor
    return sorted(spans, key=lambda item: item[0])


def parse_operation(text: str, products: list[object]) -> dict:
    normalized = normalize(text)
    has_sale = bool(re.search(r"\b(vendu|vends|vente|doit|credit)\b", normalized))
    has_purchase = bool(re.search(r"\b(achete|achat|approvisionne)\b", normalized))
    has_expense = bool(re.search(
        r"\b(depense|paye|transport|loyer|electricite)\b", normalized))
    stock_in = bool(re.search(
        r"\b(ajoute|ajouter|ajoutee|met|mets|mettre|recu|recois|entree|rentre)\b",
        normalized))
    stock_out = bool(re.search(
        r"\b(retire|retirer|sorti|sortie|sors|enleve|diminue|perdu|perte|casse|brise)\b",
        normalized))
    explicit_stock = bool(re.search(r"\b(stock|inventaire)\b", normalized))
    stock_unit = bool(re.search(
        r"\b(sacs?|cartons?|kg|kilos?|bidons?|bouteilles?|unites?|pieces?|boites?)\b",
        normalized))
    named_product = any(
        normalize(product.name).strip() in normalized
        for product in products if normalize(product.name).strip())
    ambiguities: list[str] = []
    if has_sale and has_purchase:
        kind = "unknown"
        ambiguities.append("La phrase semble contenir une vente et un achat; décrivez une seule opération.")
    elif has_sale:
        kind = "sale"
    elif has_purchase:
        kind = "purchase"
    elif stock_in and stock_out:
        kind = "unknown"
        ambiguities.append("La phrase contient une entrée et une sortie de stock; décrivez un seul mouvement.")
    elif stock_in or stock_out:
        if explicit_stock or stock_unit or named_product:
            kind = "stock_adjust"
        else:
            kind = "unknown"
            ambiguities.append("Précisez le produit et sa quantité pour décrire un mouvement de stock.")
    elif has_expense:
        kind = "expense"
    else:
        kind = "unknown"
    numbers = extract_numbers(text)
    matched = None
    raw_candidate = ""
    if kind in {"sale", "purchase", "stock_adjust"}:
        residual = re.sub(r"\d[\d\s.,]*", " ", normalized)
        residual = re.sub(r"\b[dl]'", " ", residual)
        residual = " ".join(word for word in residual.split() if word not in IGNORED_PRODUCT_WORDS and word not in NUMBER_WORDS)
        raw_candidate = residual.strip()
        candidates = []
        for product in products:
            name = normalize(product.name).strip()
            query_tokens, name_tokens = set(raw_candidate.split()), set(name.split())
            if name and name in normalized:
                score = 1.0
            elif query_tokens and query_tokens.issubset(name_tokens):
                score = 0.8
            else:
                score = SequenceMatcher(None, raw_candidate, name).ratio()
            if score >= 0.62:
                candidates.append((score, product))
        candidates.sort(key=lambda item: item[0], reverse=True)
        if candidates:
            matched = candidates[0][1]
            if len(candidates) > 1 and candidates[0][0] - candidates[1][0] < 0.08:
                ambiguities.append("Plusieurs produits correspondent; choisissez la bonne fiche.")
            elif candidates[0][0] < 0.8:
                ambiguities.append("Vérifiez le produit proposé dans la liste avant de continuer.")
        else:
            ambiguities.append("Produit inconnu; choisissez ou créez une fiche produit.")
    debt_expression = "il me doit" in normalized or "elle me doit" in normalized
    price_marker = re.search(r"\b(a|pour|total)\b", normalized)
    if kind == "stock_adjust":
        quantity = numbers[0][2] if numbers else Decimal("0")
        if quantity <= 0:
            ambiguities.append("Quantité manquante; indiquez combien d’unités entrent ou sortent du stock.")
        amount_numbers = []
    elif kind in {"sale", "purchase"} and numbers:
        if debt_expression:
            quantity, amount_numbers = Decimal("1"), numbers
        elif len(numbers) == 1 and price_marker and numbers[0][0] > price_marker.start():
            quantity, amount_numbers = Decimal("1"), numbers
        elif len(numbers) == 1:
            quantity, amount_numbers = numbers[0][2], []
        else:
            quantity = numbers[0][2]
            # Keep the last commercial amount (for example a container size
            # may also appear earlier). If a payment amount is stated later,
            # use the last amount before that payment phrase; receipt/payment
            # is separately confirmed by the user in the app.
            payment_marker = re.search(r"\b(paye|regle|recu|encaisse)\b", normalized)
            candidates = [item for item in numbers[1:] if not payment_marker
                          or item[0] < payment_marker.start()]
            amount_numbers = candidates[-1:] if candidates else []
    else:
        quantity, amount_numbers = Decimal("1"), numbers
    amount = int(amount_numbers[-1][2]) if amount_numbers else None
    unit_match = re.search(r"\b(sacs?|cartons?|kg|kilos?|unites?|pieces?|boites?)\b", normalized)
    unit = (matched.unit if matched and matched.unit
            else unit_match.group(1) if unit_match else None)
    total_form = any(term in normalized for term in ("au total", "total de", "pour le tout"))
    unit_form = any(term in normalized for term in ("l'un", "par piece", "chacun", "unite"))
    unit_price = None
    total_amount = None
    if kind in {"sale", "purchase"}:
        if amount is None:
            catalog_price = (getattr(matched, "retail_price", 0) if kind == "sale"
                             else getattr(matched, "purchase_price", 0)) if matched else 0
            if catalog_price and quantity > 0:
                unit_price = int(catalog_price)
                total_amount = int(quantity * unit_price)
            else:
                ambiguities.append("Montant manquant; indiquez le prix unitaire ou le total.")
        elif total_form:
            total_amount = amount
            if quantity > 0 and Decimal(amount) % quantity == 0:
                unit_price = int(Decimal(amount) / quantity)
            else:
                ambiguities.append(
                    "Le total ne se répartit pas exactement entre les unités; vérifiez le prix unitaire.")
        else:
            unit_price = amount
            total_amount = int(quantity * amount)
    elif kind == "expense":
        if amount is None:
            ambiguities.append("Montant de la dépense manquant.")
            total_amount = None
        else:
            total_amount = amount
    if kind == "stock_adjust":
        total_amount = None
    if kind == "unknown" and not ambiguities:
        ambiguities.append("Type non reconnu; précisez vente, achat, dépense ou mouvement de stock.")
    confidence = (0.95 if matched and (amount is not None or kind == "stock_adjust") and not ambiguities
                  and kind != "unknown" else 0.7 if matched and amount is not None else 0.45)
    if kind == "stock_adjust" and stock_out:
        quantity = -quantity
    paid_marker = re.search(r"\b(?:a paye|paye|regle|recu|encaisse|verse)\b", normalized)
    paid_numbers = [item for item in numbers if paid_marker and item[0] > paid_marker.end()]
    amount_paid = int(paid_numbers[-1][2]) if kind == "sale" and paid_numbers else None
    return {"type": kind, "product_id": str(matched.id) if matched else None,
        "product": matched.name if matched else (raw_candidate or None), "quantity": str(quantity),
        "unit": unit, "unit_price": unit_price, "total": total_amount,
        "amount_paid": amount_paid, "confidence": confidence, "ambiguities": ambiguities}
