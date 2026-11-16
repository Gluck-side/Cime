from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.assistant_provider import VigieProvider, get_vigie_provider
from app.auth import CurrentProfile
from app.db import get_db
from app.models import Product
from app.plans import require_feature
from app.routers import adjust_stock, create_expense, create_purchase, create_sale
from app.schemas import (AssistantConfirmRequest, AssistantParseRequest,
                         AssistantParseResponse)
from app.workspace_routes import ActiveWorkspace, require_workspace_permission

router = APIRouter(prefix="/api/v1/assistant", tags=["assistant VIGIE"])


@router.post("/parse", response_model=AssistantParseResponse)
def parse_text(payload: AssistantParseRequest, profile: CurrentProfile, workspace: ActiveWorkspace,
               db: Session = Depends(get_db),
               provider: VigieProvider = Depends(get_vigie_provider)):
    require_workspace_permission(workspace, "products.read")
    require_feature(profile, db, "voice_input", workspace.id)
    products = list(db.scalars(select(Product).where(Product.workspace_id == workspace.id,
        Product.archived.is_(False))).all())
    proposal = provider.propose(payload.text, products)
    product_ids = {str(product.id) for product in products}
    if proposal.product_id is not None and proposal.product_id not in product_ids:
        proposal = proposal.model_copy(update={
            "product_id": None,
            "ambiguities": [*proposal.ambiguities,
                            "Le produit proposé doit être choisi dans votre catalogue."],
        })
    return {"proposal": proposal, "saved": False,
            "message": "Vérifiez la proposition. Rien n’a été enregistré.",
            "assistant": {"name": "VIGIE", "provider": provider.provider_id,
                          "external": provider.external}}


@router.post("/confirm")
def confirm_operation(payload: AssistantConfirmRequest, profile: CurrentProfile,
                      workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    require_feature(profile, db, "voice_input", workspace.id)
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
    raise HTTPException(422, "Aucune opération à confirmer.")
