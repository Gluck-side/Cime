"""Add workspace-scoped operational records for business domains.

Revision ID: 20261105234636_workspace_domain_tools
Revises: 20261106_payment_provider
"""
from alembic import op
import sqlalchemy as sa


revision = "20261105234636_workspace_domain_tools"
down_revision = "20261106_payment_provider"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "workspace_domain_records",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("workspace_id", sa.Uuid(), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("domain", sa.String(length=24), nullable=False),
        sa.Column("record_type", sa.String(length=48), nullable=False),
        sa.Column("title", sa.String(length=160), nullable=False),
        sa.Column("occurred_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("data", sa.JSON(), server_default=sa.text("'{}'"), nullable=False),
        sa.Column("idempotency_key", sa.Uuid(), nullable=True),
        sa.Column("revision", sa.Integer(), server_default=sa.text("1"), nullable=False),
        sa.Column("archived", sa.Boolean(), server_default=sa.text("false"), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True),
                  server_default=sa.text("CURRENT_TIMESTAMP"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True),
                  server_default=sa.text("CURRENT_TIMESTAMP"), nullable=False),
        sa.CheckConstraint(
            "domain IN ('family','business','agriculture','livestock','restaurant','hospitality','import_export')",
            name="workspace_domain_records_domain_check"),
        sa.CheckConstraint("revision >= 1", name="workspace_domain_records_revision_check"),
        sa.ForeignKeyConstraint(["created_by"], ["profiles.id"]),
        sa.ForeignKeyConstraint(["workspace_id"], ["workspaces.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("workspace_id", "idempotency_key",
                            name="uq_workspace_domain_record_idempotency"),
    )
    op.create_index("ix_workspace_domain_records_workspace_id",
                    "workspace_domain_records", ["workspace_id"], unique=False)
    op.create_index("ix_workspace_domain_records_created_by",
                    "workspace_domain_records", ["created_by"], unique=False)
    op.create_index("ix_workspace_domain_records_scope", "workspace_domain_records",
        ["workspace_id", "domain", "record_type", "archived", "created_at"], unique=False)
    op.create_index("ix_workspace_domain_records_workspace_occurred",
        "workspace_domain_records", ["workspace_id", "occurred_at"], unique=False)


def downgrade():
    bind = op.get_bind()
    count = bind.execute(sa.text("SELECT count(*) FROM workspace_domain_records")).scalar_one()
    if count:
        raise RuntimeError(
            "Downgrade blocked: workspace domain records exist; export and approve a data-retention plan first.")
    op.drop_index("ix_workspace_domain_records_scope", table_name="workspace_domain_records")
    op.drop_index("ix_workspace_domain_records_workspace_occurred",
                  table_name="workspace_domain_records")
    op.drop_index("ix_workspace_domain_records_created_by", table_name="workspace_domain_records")
    op.drop_index("ix_workspace_domain_records_workspace_id", table_name="workspace_domain_records")
    op.drop_table("workspace_domain_records")
