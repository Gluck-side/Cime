"""Persist initial member quotas and configurable WhatsApp support contact."""
from alembic import op
import sqlalchemy as sa

revision = "20261105_platform_support"
down_revision = "20261104_workspace_invites"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "platform_settings",
        sa.Column("key", sa.String(length=64), primary_key=True),
        sa.Column("value", sa.String(length=255), nullable=False),
        sa.Column("updated_by", sa.Uuid(), sa.ForeignKey("profiles.id"), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("key IN ('support_whatsapp_number')", name="platform_settings_key_check"),
    )

    op.execute(sa.text("""
        INSERT INTO subscription_plans
          (code, label, description, monthly_price, billing_period, period_months,
           sort_order, max_products, max_operations_month, max_open_credits,
           history_days, voice_minutes, max_members,
           owner_counts_toward_member_limit, features, active)
        VALUES
          ('basic', 'Basique', '', 3000, 'monthly', 1, 1, 25, 150, 15, 3650, 60, 2, true,
           '{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true}'::json, true),
          ('standard', 'Standard', '', 7500, 'monthly', 1, 2, 60, 500, 25, 3650, 160, 5, true,
           '{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true,"alerts":true,"full_debts":true,"detailed_pdf":true,"csv_export":true,"analytics":true}'::json, true),
          ('complete', 'Complet', '', 15000, 'monthly', 1, 3, 150, 1500, 50, 3650, 300, 10, true,
           '{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true,"alerts":true,"full_debts":true,"detailed_pdf":true,"csv_export":true,"analytics":true,"assistant_advanced":true,"forecasts":true,"anomalies":true}'::json, true)
        ON CONFLICT (code) DO UPDATE SET
          max_members = COALESCE(subscription_plans.max_members, EXCLUDED.max_members),
          owner_counts_toward_member_limit = COALESCE(
            subscription_plans.owner_counts_toward_member_limit,
            EXCLUDED.owner_counts_toward_member_limit)
    """))


def downgrade():
    op.drop_table("platform_settings")
    # Keep the initialized quota values on downgrade: removing data would
    # silently reopen invitations, so a manual reviewed rollback is required.
