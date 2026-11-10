import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth import CurrentProfile
from app.db import get_db
from app.marketplace_schemas import (
    BusinessProfileRead, BusinessProfileUpdate, ConversationCreate,
    ConversationRead, ListingCreate, ListingRead, ListingUpdate,
    MessageCreate, MessageRead,
)
from app.models import (
    MarketplaceBusinessProfile, MarketplaceConversation,
    MarketplaceListing, MarketplaceMessage, Profile, Workspace,
)
from app.workspace_routes import (
    ActiveWorkspace, _fresh_write_context, require_workspace_permission,
)


router = APIRouter(prefix="/api/v1/marketplace", tags=["marché GLUCK ONE"])


def _require_business_workspace(workspace: ActiveWorkspace, db: Session) -> None:
    kind = db.scalar(select(Workspace.workspace_type).where(Workspace.id == workspace.id))
    if kind != "business":
        raise HTTPException(403, "Le marché est réservé aux espaces Entreprise.")
    require_workspace_permission(workspace, "workspace.read")


def _listing_read(listing: MarketplaceListing, seller_name: str) -> ListingRead:
    return ListingRead(
        id=listing.id, title=listing.title, description=listing.description,
        category=listing.category, unit=listing.unit, price=listing.price,
        currency_code=listing.currency_code, status=listing.status,
        listing_kind=listing.listing_kind,
        seller_name=seller_name, created_at=listing.created_at,
        updated_at=listing.updated_at,
    )


@router.get("/listings", response_model=list[ListingRead])
def browse_listings(
    profile: CurrentProfile,
    workspace: ActiveWorkspace,
    db: Session = Depends(get_db),
    q: str | None = Query(default=None, max_length=100),
    category: str | None = Query(default=None, max_length=80),
    listing_kind: str | None = Query(default=None, pattern="^(product|service)$"),
    limit: int = Query(default=30, ge=1, le=100),
    offset: int = Query(default=0, ge=0, le=10000),
):
    _require_business_workspace(workspace, db)
    stmt = (select(MarketplaceListing, Workspace.name)
            .join(Workspace, Workspace.id == MarketplaceListing.workspace_id)
            .where(MarketplaceListing.status == "active",
                   Workspace.workspace_type == "business",
                   MarketplaceListing.workspace_id != workspace.id))
    if q and q.strip():
        term = f"%{q.strip()}%"
        stmt = stmt.where(or_(MarketplaceListing.title.ilike(term),
                              MarketplaceListing.description.ilike(term),
                              MarketplaceListing.category.ilike(term)))
    if category and category.strip():
        stmt = stmt.where(MarketplaceListing.category.ilike(category.strip()))
    if listing_kind:
        stmt = stmt.where(MarketplaceListing.listing_kind == listing_kind)
    rows = db.execute(stmt.order_by(MarketplaceListing.created_at.desc(),
                                    MarketplaceListing.id).offset(offset).limit(limit)).all()
    return [_listing_read(listing, seller_name) for listing, seller_name in rows]


@router.get("/my-listings", response_model=list[ListingRead])
def my_listings(profile: CurrentProfile, workspace: ActiveWorkspace,
                db: Session = Depends(get_db)):
    _require_business_workspace(workspace, db)
    require_workspace_permission(workspace, "products.write")
    rows = db.execute(select(MarketplaceListing, Workspace.name)
        .join(Workspace, Workspace.id == MarketplaceListing.workspace_id)
        .where(MarketplaceListing.workspace_id == workspace.id,
               MarketplaceListing.status != "removed")
        .order_by(MarketplaceListing.updated_at.desc(), MarketplaceListing.id)).all()
    return [_listing_read(listing, seller_name) for listing, seller_name in rows]


@router.post("/listings", response_model=ListingRead, status_code=201)
def create_listing(payload: ListingCreate, profile: CurrentProfile,
                   workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    _require_business_workspace(workspace, db)
    _fresh_write_context(workspace.id, profile, db, "products.write")
    listing = MarketplaceListing(workspace_id=workspace.id, created_by=profile.id,
                                 **payload.model_dump())
    db.add(listing)
    db.commit()
    db.refresh(listing)
    seller_name = db.scalar(select(Workspace.name).where(Workspace.id == workspace.id)) or "Commerçant"
    return _listing_read(listing, seller_name)


@router.patch("/listings/{listing_id}", response_model=ListingRead)
def update_listing(listing_id: uuid.UUID, payload: ListingUpdate,
                   profile: CurrentProfile, workspace: ActiveWorkspace,
                   db: Session = Depends(get_db)):
    _require_business_workspace(workspace, db)
    _fresh_write_context(workspace.id, profile, db, "products.write")
    listing = db.scalar(select(MarketplaceListing).where(
        MarketplaceListing.id == listing_id,
        MarketplaceListing.workspace_id == workspace.id).with_for_update())
    if listing is None:
        raise HTTPException(404, "Annonce introuvable.")
    for key, value in payload.model_dump(exclude_unset=True).items():
        if key == "title" and value is not None:
            value = value.strip()
            if not value:
                raise HTTPException(422, "Le titre ne peut pas être vide.")
        if key in {"description", "category"} and value is not None:
            value = value.strip() or None
        if key == "unit" and value is not None:
            value = value.strip()
            if not value:
                raise HTTPException(422, "L’unité ne peut pas être vide.")
        setattr(listing, key, value)
    listing.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(listing)
    seller_name = db.scalar(select(Workspace.name).where(Workspace.id == workspace.id)) or "Commerçant"
    return _listing_read(listing, seller_name)


@router.get("/directory/me", response_model=BusinessProfileRead | None)
def read_my_business_profile(profile: CurrentProfile, workspace: ActiveWorkspace,
                             db: Session = Depends(get_db)):
    _require_business_workspace(workspace, db)
    require_workspace_permission(workspace, "workspace.settings.manage")
    return db.get(MarketplaceBusinessProfile, workspace.id)


@router.put("/directory/me", response_model=BusinessProfileRead)
def update_my_business_profile(payload: BusinessProfileUpdate,
                               profile: CurrentProfile, workspace: ActiveWorkspace,
                               db: Session = Depends(get_db)):
    _require_business_workspace(workspace, db)
    context = _fresh_write_context(workspace.id, profile, db,
                                  "workspace.settings.manage")
    value = payload.model_dump()
    row = db.get(MarketplaceBusinessProfile, context.id)
    if row is None:
        row = MarketplaceBusinessProfile(workspace_id=context.id, **value)
        db.add(row)
    else:
        for key, item in value.items():
            setattr(row, key, item)
    row.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(row)
    return row


@router.get("/directory/businesses", response_model=list[BusinessProfileRead])
def browse_business_directory(profile: CurrentProfile, workspace: ActiveWorkspace,
                              db: Session = Depends(get_db),
                              q: str | None = Query(default=None, max_length=100),
                              category: str | None = Query(default=None, max_length=80),
                              limit: int = Query(default=30, ge=1, le=100),
                              offset: int = Query(default=0, ge=0, le=10000)):
    _require_business_workspace(workspace, db)
    require_workspace_permission(workspace, "products.write")
    has_active_service = db.scalar(select(MarketplaceListing.id).where(
        MarketplaceListing.workspace_id == workspace.id,
        MarketplaceListing.listing_kind == "service",
        MarketplaceListing.status == "active").limit(1))
    if has_active_service is None:
        return []
    stmt = select(MarketplaceBusinessProfile).join(
        Workspace, Workspace.id == MarketplaceBusinessProfile.workspace_id).where(
        MarketplaceBusinessProfile.accepts_service_offers.is_(True),
        MarketplaceBusinessProfile.workspace_id != workspace.id,
        Workspace.workspace_type == "business")
    if q and q.strip():
        term = f"%{q.strip()}%"
        stmt = stmt.where(or_(MarketplaceBusinessProfile.public_name.ilike(term),
                              MarketplaceBusinessProfile.description.ilike(term),
                              MarketplaceBusinessProfile.category.ilike(term)))
    if category and category.strip():
        stmt = stmt.where(MarketplaceBusinessProfile.category.ilike(category.strip()))
    return list(db.scalars(stmt.order_by(
        MarketplaceBusinessProfile.updated_at.desc(),
        MarketplaceBusinessProfile.workspace_id).offset(offset).limit(limit)).all())


@router.post("/directory/businesses/{recipient_workspace_id}/contact",
             response_model=ConversationRead, status_code=201)
def contact_directory_business(recipient_workspace_id: uuid.UUID,
                               profile: CurrentProfile, workspace: ActiveWorkspace,
                               db: Session = Depends(get_db)):
    current_workspace = _fresh_write_context(
        workspace.id, profile, db, "products.write")
    _require_business_workspace(current_workspace, db)
    has_active_service = db.scalar(select(MarketplaceListing.id).where(
        MarketplaceListing.workspace_id == workspace.id,
        MarketplaceListing.listing_kind == "service",
        MarketplaceListing.status == "active").limit(1))
    if has_active_service is None:
        raise HTTPException(403, "Publiez d’abord une offre de prestation active pour rechercher des clients.")
    return start_conversation(ConversationCreate(
        recipient_workspace_id=recipient_workspace_id), profile, workspace, db)


@router.get("/conversations", response_model=list[ConversationRead])
def list_conversations(profile: CurrentProfile, workspace: ActiveWorkspace,
                       db: Session = Depends(get_db),
                       limit: int = Query(default=50, ge=1, le=100)):
    _require_business_workspace(workspace, db)
    clauses = [MarketplaceConversation.buyer_workspace_id == workspace.id,
               MarketplaceConversation.buyer_user_id == profile.id]
    if workspace.allows("products.write"):
        clauses.append(MarketplaceConversation.seller_workspace_id == workspace.id)
    rows = db.execute(
        select(MarketplaceConversation, MarketplaceListing.title,
               Workspace.name)
        .outerjoin(MarketplaceListing, MarketplaceListing.id == MarketplaceConversation.listing_id)
        .join(Workspace, Workspace.id == MarketplaceConversation.seller_workspace_id)
        .where(or_(*clauses))
        .order_by(MarketplaceConversation.updated_at.desc())
        .limit(limit)
    ).all()
    result = []
    for conversation, listing_title, seller_name in rows:
        if conversation.seller_workspace_id == workspace.id:
            buyer_name = db.scalar(select(Workspace.name).where(
                Workspace.id == conversation.buyer_workspace_id)) or "Commerçant"
            counterpart = buyer_name
        else:
            if conversation.listing_id is None:
                business_profile = db.get(
                    MarketplaceBusinessProfile,
                    conversation.seller_workspace_id,
                )
                seller_name = (
                    business_profile.public_name if business_profile else seller_name
                )
            counterpart = seller_name
        result.append(ConversationRead(
            id=conversation.id, listing_id=conversation.listing_id,
            title=listing_title or conversation.subject, counterpart_name=counterpart,
            updated_at=conversation.updated_at,
        ))
    return result


def _authorized_conversation(conversation_id: uuid.UUID, profile: Profile,
                             workspace: ActiveWorkspace, db: Session) -> MarketplaceConversation:
    current_workspace = _fresh_write_context(
        workspace.id, profile, db, "workspace.read")
    _require_business_workspace(current_workspace, db)
    conversation = db.get(MarketplaceConversation, conversation_id)
    if conversation is None:
        raise HTTPException(404, "Conversation introuvable.")
    buyer = (current_workspace.id == conversation.buyer_workspace_id
             and profile.id == conversation.buyer_user_id)
    seller = current_workspace.id == conversation.seller_workspace_id
    if seller and not buyer:
        require_workspace_permission(current_workspace, "products.write")
    if not (buyer or seller):
        raise HTTPException(404, "Conversation introuvable.")
    return conversation


@router.post("/conversations", response_model=ConversationRead, status_code=201)
def start_conversation(payload: ConversationCreate, profile: CurrentProfile,
                       workspace: ActiveWorkspace, db: Session = Depends(get_db)):
    current_workspace = _fresh_write_context(
        workspace.id, profile, db, "workspace.read")
    _require_business_workspace(current_workspace, db)
    listing = None
    directory_profile = None
    if payload.listing_id is not None:
        listing = db.scalar(select(MarketplaceListing).join(
            Workspace, Workspace.id == MarketplaceListing.workspace_id).where(
            MarketplaceListing.id == payload.listing_id,
            MarketplaceListing.status == "active",
            Workspace.workspace_type == "business"))
        if listing is None:
            raise HTTPException(404, "Annonce indisponible.")
        seller_workspace_id = listing.workspace_id
        subject = listing.title
    else:
        directory_profile = db.scalar(select(MarketplaceBusinessProfile).join(
            Workspace, Workspace.id == MarketplaceBusinessProfile.workspace_id).where(
            MarketplaceBusinessProfile.workspace_id == payload.recipient_workspace_id,
            MarketplaceBusinessProfile.accepts_service_offers.is_(True),
            Workspace.workspace_type == "business"))
        if directory_profile is None:
            raise HTTPException(404, "Cette entreprise n’accepte pas de nouveaux contacts.")
        seller_workspace_id = directory_profile.workspace_id
        subject = "Proposition de prestation"
    if seller_workspace_id == workspace.id:
        raise HTTPException(409, "Vous ne pouvez pas contacter votre propre entreprise.")
    conversation_filter = [
        MarketplaceConversation.seller_workspace_id == seller_workspace_id,
        MarketplaceConversation.buyer_workspace_id == current_workspace.id,
        MarketplaceConversation.buyer_user_id == profile.id,
    ]
    conversation_filter.append(MarketplaceConversation.listing_id == listing.id
        if listing is not None else MarketplaceConversation.listing_id.is_(None))
    conversation = db.scalar(select(MarketplaceConversation).where(*conversation_filter))
    if conversation is None:
        conversation = MarketplaceConversation(
            listing_id=listing.id if listing else None,
            seller_workspace_id=seller_workspace_id,
            buyer_workspace_id=current_workspace.id, buyer_user_id=profile.id,
            subject=subject)
        db.add(conversation)
        try:
            db.commit()
        except IntegrityError:
            db.rollback()
            conversation = db.scalar(select(MarketplaceConversation).where(
                MarketplaceConversation.seller_workspace_id == seller_workspace_id,
                MarketplaceConversation.listing_id == (listing.id if listing else None),
                MarketplaceConversation.buyer_workspace_id == current_workspace.id,
                MarketplaceConversation.buyer_user_id == profile.id))
            if conversation is None:
                raise
        else:
            db.refresh(conversation)
    seller_name = (directory_profile.public_name if directory_profile else
        db.scalar(select(Workspace.name).where(Workspace.id == seller_workspace_id))) or "Commerçant"
    return ConversationRead(
        id=conversation.id, listing_id=listing.id if listing else None, title=subject,
        counterpart_name=seller_name, updated_at=conversation.updated_at)


@router.get("/conversations/{conversation_id}/messages", response_model=list[MessageRead])
def get_messages(conversation_id: uuid.UUID, profile: CurrentProfile,
                 workspace: ActiveWorkspace, db: Session = Depends(get_db),
                 limit: int = Query(default=100, ge=1, le=200)):
    _authorized_conversation(conversation_id, profile, workspace, db)
    rows = db.execute(select(MarketplaceMessage, Workspace.name).join(
        Workspace, Workspace.id == MarketplaceMessage.sender_workspace_id).where(
        MarketplaceMessage.conversation_id == conversation_id)
        .order_by(MarketplaceMessage.created_at.desc(), MarketplaceMessage.id.desc())
        .limit(limit)).all()
    rows.reverse()
    return [MessageRead(id=message.id, sender_name=sender_name,
        mine=message.sender_user_id == profile.id, body=message.body,
        created_at=message.created_at) for message, sender_name in rows]


@router.post("/conversations/{conversation_id}/messages", response_model=MessageRead,
             status_code=201)
def send_message(conversation_id: uuid.UUID, payload: MessageCreate,
                 profile: CurrentProfile, workspace: ActiveWorkspace,
                 db: Session = Depends(get_db)):
    conversation = _authorized_conversation(conversation_id, profile, workspace, db)
    message = MarketplaceMessage(conversation_id=conversation.id,
        sender_workspace_id=workspace.id, sender_user_id=profile.id,
        body=payload.body)
    conversation.updated_at = datetime.now(timezone.utc)
    db.add(message)
    db.commit()
    db.refresh(message)
    sender_name = db.scalar(select(Workspace.name).where(
        Workspace.id == workspace.id)) or "Commerçant"
    return MessageRead(id=message.id, sender_name=sender_name,
        mine=True, body=message.body, created_at=message.created_at)
