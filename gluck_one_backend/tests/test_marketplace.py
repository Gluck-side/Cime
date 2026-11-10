import uuid

from app.auth import current_profile
from app.models import (
    MarketplaceBusinessProfile, MarketplaceConversation, MarketplaceMessage, MarketplaceListing,
    Profile, Role, Workspace, WorkspaceMember, WorkspaceType,
)
from app.workspace_routes import WorkspaceContext, resolve_workspace


def _workspace(db, user, name):
    if db.get(WorkspaceType, "business") is None:
        db.add(WorkspaceType(code="business", label="Entreprise", enabled=True))
        db.flush()
    workspace = Workspace(workspace_type="business", name=name,
                          owner_user_id=user.id, created_by=user.id)
    db.add(workspace)
    db.commit()
    return workspace


def _as_user(user):
    return lambda: user


def test_marketplace_listings_and_private_conversations_are_workspace_scoped(client, database):
    seller = client.current_user
    db = database()
    seller_workspace = _workspace(db, seller, "Vendeur Alpha")
    buyer = Profile(id=uuid.uuid4(), role=Role.merchant)
    stranger = Profile(id=uuid.uuid4(), role=Role.merchant)
    db.add_all([buyer, stranger])
    db.commit()
    buyer_workspace = _workspace(db, buyer, "Acheteur Beta")
    stranger_workspace = _workspace(db, stranger, "Autre entreprise")
    db.close()

    headers = {"X-Workspace-ID": str(seller_workspace.id)}
    response = client.post("/api/v1/marketplace/listings", headers=headers, json={
        "title": "Farine de maïs", "description": "Sacs disponibles sur commande.",
        "category": "Céréales", "unit": "sac", "price": 12500,
    })
    assert response.status_code == 201
    listing = response.json()
    assert listing["seller_name"] == "Vendeur Alpha"
    assert "workspace_id" not in listing
    assert "created_by" not in listing
    assert "stock_quantity" not in listing
    assert "purchase_price" not in listing

    client.app.dependency_overrides[current_profile] = _as_user(buyer)
    buyer_headers = {"X-Workspace-ID": str(buyer_workspace.id)}
    found = client.get("/api/v1/marketplace/listings?q=farine", headers=buyer_headers)
    assert found.status_code == 200
    assert [row["id"] for row in found.json()] == [listing["id"]]
    assert client.post("/api/v1/marketplace/conversations",
        headers=buyer_headers, json={"listing_id": listing["id"]}).status_code == 201
    conversation = client.post("/api/v1/marketplace/conversations",
        headers=buyer_headers, json={"listing_id": listing["id"]}).json()
    assert conversation["counterpart_name"] == "Vendeur Alpha"

    sent = client.post(
        f"/api/v1/marketplace/conversations/{conversation['id']}/messages",
        headers=buyer_headers, json={"body": "Bonjour, la farine est-elle disponible ?"})
    assert sent.status_code == 201 and sent.json()["mine"] is True
    messages = client.get(
        f"/api/v1/marketplace/conversations/{conversation['id']}/messages",
        headers=buyer_headers)
    assert [row["body"] for row in messages.json()] == ["Bonjour, la farine est-elle disponible ?"]

    client.app.dependency_overrides[current_profile] = _as_user(seller)
    seller_headers = {"X-Workspace-ID": str(seller_workspace.id)}
    inbox = client.get("/api/v1/marketplace/conversations", headers=seller_headers)
    assert inbox.status_code == 200
    assert inbox.json()[0]["counterpart_name"] == "Acheteur Beta"
    seller_reply = client.post(
        f"/api/v1/marketplace/conversations/{conversation['id']}/messages",
        headers=seller_headers, json={"body": "Oui, nous avons du stock."})
    assert seller_reply.status_code == 201
    assert seller_reply.json()["mine"] is True

    client.app.dependency_overrides[current_profile] = _as_user(stranger)
    hidden = client.get(
        f"/api/v1/marketplace/conversations/{conversation['id']}/messages",
        headers={"X-Workspace-ID": str(stranger_workspace.id)})
    assert hidden.status_code == 404

    db = database()
    assert db.query(MarketplaceListing).count() == 1
    assert db.query(MarketplaceConversation).count() == 1
    assert db.query(MarketplaceMessage).count() == 2
    db.close()


def test_marketplace_pause_hides_listing_and_owner_cannot_edit_other_company(client, database):
    owner = client.current_user
    db = database()
    owner_workspace = _workspace(db, owner, "Entreprise du propriétaire")
    other_user = Profile(id=uuid.uuid4(), role=Role.merchant)
    db.add(other_user)
    db.commit()
    other_workspace = _workspace(db, other_user, "Autre vendeur")
    db.close()

    headers = {"X-Workspace-ID": str(owner_workspace.id)}
    created = client.post("/api/v1/marketplace/listings", headers=headers, json={
        "title": "Savon", "unit": "pièce", "price": 500,
    }).json()
    forbidden = client.patch(
        f"/api/v1/marketplace/listings/{created['id']}",
        headers={"X-Workspace-ID": str(other_workspace.id)},
        json={"title": "Annonce détournée"})
    assert forbidden.status_code == 404
    paused = client.patch(
        f"/api/v1/marketplace/listings/{created['id']}",
        headers=headers, json={"status": "paused"})
    assert paused.status_code == 200
    assert client.get("/api/v1/marketplace/listings", headers=headers).json() == []


def test_provider_directory_only_exposes_opted_in_businesses_and_keeps_contact_private(
        client, database):
    provider = client.current_user
    db = database()
    provider_workspace = _workspace(db, provider, "Prestataire")
    opted_user = Profile(id=uuid.uuid4(), role=Role.merchant)
    private_user = Profile(id=uuid.uuid4(), role=Role.merchant)
    db.add_all([opted_user, private_user])
    db.commit()
    opted_workspace = _workspace(db, opted_user, "Entreprise volontaire")
    private_workspace = _workspace(db, private_user, "Entreprise privée")
    db.add(MarketplaceBusinessProfile(workspace_id=opted_workspace.id,
        public_name="Commerce ouvert", category="Commerce",
        description="Recherche des propositions logistiques.",
        accepts_service_offers=True))
    db.add(MarketplaceBusinessProfile(workspace_id=private_workspace.id,
        public_name="Profil caché", accepts_service_offers=False))
    db.commit()
    db.close()

    provider_headers = {"X-Workspace-ID": str(provider_workspace.id)}
    no_service = client.get("/api/v1/marketplace/directory/businesses",
                            headers=provider_headers)
    assert no_service.status_code == 200 and no_service.json() == []
    service = client.post("/api/v1/marketplace/listings", headers=provider_headers, json={
        "listing_kind": "service", "title": "Livraison urbaine",
        "description": "Transport de marchandises.", "unit": "course", "price": 3000,
    })
    assert service.status_code == 201
    directory = client.get("/api/v1/marketplace/directory/businesses?q=ouvert",
                           headers=provider_headers)
    assert directory.status_code == 200
    assert [row["workspace_id"] for row in directory.json()] == [str(opted_workspace.id)]
    assert "phone_number" not in directory.json()[0]
    assert "email" not in directory.json()[0]

    contact = client.post(
        f"/api/v1/marketplace/directory/businesses/{opted_workspace.id}/contact",
        headers=provider_headers)
    assert contact.status_code == 201
    conversation = contact.json()
    assert conversation["listing_id"] is None
    assert conversation["counterpart_name"] == "Commerce ouvert"

    private_contact = client.post(
        f"/api/v1/marketplace/directory/businesses/{private_workspace.id}/contact",
        headers=provider_headers)
    assert private_contact.status_code == 404


def test_revoked_seller_membership_cannot_send_using_stale_workspace_context(
        client, database):
    seller_owner = client.current_user
    db = database()
    seller_workspace = _workspace(db, seller_owner, "Boutique seller")
    buyer = Profile(id=uuid.uuid4(), role=Role.merchant)
    seller_member = Profile(id=uuid.uuid4(), role=Role.merchant)
    db.add_all([buyer, seller_member])
    db.commit()
    buyer_workspace = _workspace(db, buyer, "Acheteur")
    member = WorkspaceMember(
        workspace_id=seller_workspace.id,
        user_id=seller_member.id,
        role="manager",
        status="active",
        invited_by=seller_owner.id,
    )
    listing = MarketplaceListing(
        workspace_id=seller_workspace.id,
        created_by=seller_owner.id,
        title="Huile",
        unit="bidon",
        price=12000,
    )
    db.add_all([member, listing])
    db.flush()
    conversation = MarketplaceConversation(
        listing_id=listing.id,
        seller_workspace_id=seller_workspace.id,
        buyer_workspace_id=buyer_workspace.id,
        buyer_user_id=buyer.id,
        subject=listing.title,
    )
    db.add(conversation)
    db.commit()
    stale_context = WorkspaceContext(
        id=seller_workspace.id,
        owner_user_id=seller_owner.id,
        role="manager",
        is_owner=False,
        permissions=frozenset({"workspace.read", "products.write"}),
    )
    member.status = "removed"
    db.commit()
    db.close()

    client.app.dependency_overrides[current_profile] = _as_user(seller_member)
    client.app.dependency_overrides[resolve_workspace] = lambda: stale_context
    response = client.post(
        f"/api/v1/marketplace/conversations/{conversation.id}/messages",
        headers={"X-Workspace-ID": str(seller_workspace.id)},
        json={"body": "Offre après révocation"},
    )

    assert response.status_code == 404
    db = database()
    assert db.query(MarketplaceMessage).count() == 0
    db.close()
