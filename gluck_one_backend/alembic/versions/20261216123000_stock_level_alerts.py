"""Add workspace-scoped in-app notifications for low stock."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "20261216123000_stock_level_alerts"
down_revision = "20261202_vigie_runtime_quotas"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "stock_level_alerts",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column("workspace_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("product_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("title", sa.String(length=120), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column("active", sa.Boolean(), server_default=sa.true(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("resolved_at", sa.DateTime(timezone=True), nullable=True),
        sa.ForeignKeyConstraint(["workspace_id"], ["workspaces.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["product_id"], ["products.id"], ondelete="CASCADE"),
        sa.UniqueConstraint("workspace_id", "product_id",
                            name="uq_stock_level_alert_workspace_product"),
    )
    op.create_index("ix_stock_level_alerts_active_created", "stock_level_alerts",
                    ["workspace_id", "active", "created_at"])
    op.create_table(
        "stock_level_alert_reads",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("alert_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("read_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["profiles.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["alert_id"], ["stock_level_alerts.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("user_id", "alert_id"),
    )


def downgrade():
    bind = op.get_bind()
    has_alerts = bind.execute(sa.text(
        "SELECT EXISTS (SELECT 1 FROM stock_level_alerts)"
    )).scalar_one()
    if has_alerts:
        raise RuntimeError(
            "Downgrade blocked: stock alert state exists; preserve notification data."
        )
    op.drop_table("stock_level_alert_reads")
    op.drop_index("ix_stock_level_alerts_active_created", table_name="stock_level_alerts")
    op.drop_table("stock_level_alerts")
