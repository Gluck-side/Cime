"""Add private marketplace listings and merchant conversations."""
from alembic import op
import sqlalchemy as sa


revision = "20261108120000_marketplace"
down_revision = "20261107120000_association_tools"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "marketplace_listings",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("workspace_id", sa.Uuid(), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("title", sa.String(length=120), nullable=False),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("category", sa.String(length=80), nullable=True),
        sa.Column("unit", sa.String(length=32), nullable=False),
        sa.Column("price", sa.Integer(), nullable=False),
        sa.Column("currency_code", sa.String(length=3), server_default="XOF", nullable=False),
        sa.Column("listing_kind", sa.String(length=16), server_default="product", nullable=False),
        sa.Column("status", sa.String(length=16), server_default="active", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("price >= 0", name="marketplace_listing_price_nonnegative"),
        sa.CheckConstraint("status IN ('active','paused','removed')", name="marketplace_listing_status_check"),
        sa.CheckConstraint("listing_kind IN ('product','service')", name="marketplace_listing_kind_check"),
        sa.ForeignKeyConstraint(["workspace_id"], ["workspaces.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["created_by"], ["profiles.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_marketplace_listings_status_created", "marketplace_listings", ["status", "created_at"])
    op.create_index("ix_marketplace_listings_workspace_status", "marketplace_listings", ["workspace_id", "status"])
    op.create_index("ix_marketplace_listings_created_by", "marketplace_listings", ["created_by"])

    op.create_table(
        "marketplace_conversations",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("listing_id", sa.Uuid(), nullable=True),
        sa.Column("seller_workspace_id", sa.Uuid(), nullable=False),
        sa.Column("buyer_workspace_id", sa.Uuid(), nullable=False),
        sa.Column("buyer_user_id", sa.Uuid(), nullable=False),
        sa.Column("subject", sa.String(length=120), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(["listing_id"], ["marketplace_listings.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["seller_workspace_id"], ["workspaces.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["buyer_workspace_id"], ["workspaces.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["buyer_user_id"], ["profiles.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("uq_marketplace_listing_buyer_workspace_user", "marketplace_conversations",
        ["listing_id", "buyer_workspace_id", "buyer_user_id"], unique=True,
        postgresql_where=sa.text("listing_id IS NOT NULL"), sqlite_where=sa.text("listing_id IS NOT NULL"))
    op.create_index("uq_marketplace_directory_contact", "marketplace_conversations",
        ["seller_workspace_id", "buyer_workspace_id", "buyer_user_id"], unique=True,
        postgresql_where=sa.text("listing_id IS NULL"), sqlite_where=sa.text("listing_id IS NULL"))
    op.create_index("ix_marketplace_conversations_listing_id", "marketplace_conversations", ["listing_id"])
    op.create_index("ix_marketplace_conversations_seller_updated", "marketplace_conversations", ["seller_workspace_id", "updated_at"])
    op.create_index("ix_marketplace_conversations_buyer_workspace_id", "marketplace_conversations", ["buyer_workspace_id"])
    op.create_index("ix_marketplace_conversations_buyer_user_updated", "marketplace_conversations", ["buyer_user_id", "updated_at"])

    op.create_table(
        "marketplace_messages",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("conversation_id", sa.Uuid(), nullable=False),
        sa.Column("sender_workspace_id", sa.Uuid(), nullable=False),
        sa.Column("sender_user_id", sa.Uuid(), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("length(body) BETWEEN 1 AND 2000", name="marketplace_message_body_length_check"),
        sa.ForeignKeyConstraint(["conversation_id"], ["marketplace_conversations.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["sender_workspace_id"], ["workspaces.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["sender_user_id"], ["profiles.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_marketplace_messages_conversation_created", "marketplace_messages", ["conversation_id", "created_at", "id"])
    op.create_index("ix_marketplace_messages_sender_workspace_id", "marketplace_messages", ["sender_workspace_id"])
    op.create_index("ix_marketplace_messages_sender_user_id", "marketplace_messages", ["sender_user_id"])

    op.create_table(
        "marketplace_business_profiles",
        sa.Column("workspace_id", sa.Uuid(), nullable=False),
        sa.Column("public_name", sa.String(length=120), nullable=False),
        sa.Column("category", sa.String(length=80), nullable=True),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("accepts_service_offers", sa.Boolean(), server_default=sa.false(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(["workspace_id"], ["workspaces.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("workspace_id"),
    )


def downgrade():
    op.drop_table("marketplace_business_profiles")
    op.drop_index("ix_marketplace_messages_sender_user_id", table_name="marketplace_messages")
    op.drop_index("ix_marketplace_messages_sender_workspace_id", table_name="marketplace_messages")
    op.drop_index("ix_marketplace_messages_conversation_created", table_name="marketplace_messages")
    op.drop_table("marketplace_messages")
    op.drop_index("ix_marketplace_conversations_buyer_user_updated", table_name="marketplace_conversations")
    op.drop_index("ix_marketplace_conversations_buyer_workspace_id", table_name="marketplace_conversations")
    op.drop_index("ix_marketplace_conversations_seller_updated", table_name="marketplace_conversations")
    op.drop_index("ix_marketplace_conversations_listing_id", table_name="marketplace_conversations")
    op.drop_index("uq_marketplace_directory_contact", table_name="marketplace_conversations")
    op.drop_index("uq_marketplace_listing_buyer_workspace_user", table_name="marketplace_conversations")
    op.drop_table("marketplace_conversations")
    op.drop_index("ix_marketplace_listings_workspace_status", table_name="marketplace_listings")
    op.drop_index("ix_marketplace_listings_created_by", table_name="marketplace_listings")
    op.drop_index("ix_marketplace_listings_status_created", table_name="marketplace_listings")
    op.drop_table("marketplace_listings")
