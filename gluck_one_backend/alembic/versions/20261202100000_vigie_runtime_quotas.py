"""Add server-side VIGIE controls and privacy-minimal usage counts."""
from alembic import op
import sqlalchemy as sa


revision = "20261202_vigie_runtime_quotas"
down_revision = "20261119120000_support_email_contact"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("subscription_plans", sa.Column(
        "vigie_quotas", sa.JSON(), nullable=False,
        server_default=sa.text("'{}'")))
    op.create_table(
        "vigie_runtime_config",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("enabled", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("provider", sa.String(length=40), nullable=False,
                  server_default="local_rules"),
        sa.Column("model", sa.String(length=120), nullable=False,
                  server_default="@cf/qwen/qwen3.8-27b"),
        sa.Column("global_text_daily", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("global_text_monthly", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("updated_by", sa.Uuid(), sa.ForeignKey("profiles.id"), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False,
                  server_default=sa.func.now()),
        sa.CheckConstraint("id = 1", name="vigie_runtime_config_singleton_check"),
        sa.CheckConstraint("provider IN ('local_rules', 'cloudflare_workers_ai')",
                           name="vigie_runtime_config_provider_check"),
        sa.CheckConstraint("global_text_daily >= 0 AND global_text_monthly >= 0",
                           name="vigie_runtime_config_nonnegative_limits_check"),
    )
    op.create_table(
        "vigie_usage_events",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("workspace_id", sa.Uuid(),
                  sa.ForeignKey("workspaces.id", ondelete="CASCADE"), nullable=False),
        sa.Column("modality", sa.String(length=12), nullable=False, server_default="text"),
        sa.Column("provider", sa.String(length=40), nullable=False),
        sa.Column("status", sa.String(length=16), nullable=False, server_default="started"),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False,
                  server_default=sa.func.now()),
        sa.CheckConstraint("modality = 'text'", name="vigie_usage_events_modality_check"),
        sa.CheckConstraint("status IN ('started', 'succeeded', 'failed')",
                           name="vigie_usage_events_status_check"),
    )
    op.create_index("ix_vigie_usage_workspace_created", "vigie_usage_events",
                    ["workspace_id", "created_at"])
    op.create_index("ix_vigie_usage_global_created", "vigie_usage_events", ["created_at"])
    op.execute("INSERT INTO vigie_runtime_config (id) VALUES (1)")


def downgrade():
    bind = op.get_bind()
    has_usage = bind.execute(sa.text("SELECT EXISTS (SELECT 1 FROM vigie_usage_events)")).scalar_one()
    has_config = bind.execute(sa.text("""
        SELECT EXISTS (SELECT 1 FROM vigie_runtime_config
        WHERE enabled OR global_text_daily <> 0 OR global_text_monthly <> 0
           OR provider <> 'local_rules')
    """)).scalar_one()
    empty_limits = "'{}'::jsonb" if bind.dialect.name == "postgresql" else "'{}'"
    has_plan_limits = bind.execute(sa.text(
        f"SELECT EXISTS (SELECT 1 FROM subscription_plans WHERE vigie_quotas <> {empty_limits})"
    )).scalar_one()
    if has_usage or has_config or has_plan_limits:
        raise RuntimeError(
            "Downgrade blocked: VIGIE configuration or usage exists; preserve it before rollback.")
    op.drop_index("ix_vigie_usage_global_created", table_name="vigie_usage_events")
    op.drop_index("ix_vigie_usage_workspace_created", table_name="vigie_usage_events")
    op.drop_table("vigie_usage_events")
    op.drop_table("vigie_runtime_config")
    op.drop_column("subscription_plans", "vigie_quotas")
