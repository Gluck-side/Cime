"""Add per-user permissions for delegated CIME administrators."""
from alembic import op
import sqlalchemy as sa


revision = "20261116140000_admin_access"
down_revision = "20261112100000_legal_admin"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "admin_permission_grants",
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("permission_key", sa.String(length=64), nullable=False),
        sa.Column("granted_by", sa.Uuid(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True),
                  server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["profiles.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["granted_by"], ["profiles.id"]),
        sa.PrimaryKeyConstraint("user_id", "permission_key"),
        sa.CheckConstraint(
            "permission_key IN ("
            "'dashboard.read','integrations.read','payment_provider.read',"
            "'users.read','users.auth_support','workspaces.read',"
            "'subscriptions.read','subscriptions.manage','plans.read','plans.manage',"
            "'payments.read','payments.review','audit.read','platform.read',"
            "'legal_documents.manage','support_contact.manage','activity_settings.manage')",
            name="admin_permission_grants_key_check"),
    )


def downgrade():
    op.drop_table("admin_permission_grants")
