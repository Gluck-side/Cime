"Add dynamic subscription catalog terms and purchase snapshots."
from alembic import op
import sqlalchemy as sa

revision = "20261103_sub_catalog"
down_revision = "20261103173000_sync_created_at"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("subscription_plans", sa.Column("description", sa.Text(), server_default="", nullable=False))
    op.add_column("subscription_plans", sa.Column("billing_period", sa.String(length=16), server_default="monthly", nullable=False))
    op.add_column("subscription_plans", sa.Column("period_months", sa.Integer(), server_default="1", nullable=False))
    op.add_column("subscription_plans", sa.Column("sort_order", sa.Integer(), server_default="100", nullable=False))
    op.add_column("subscription_plans", sa.Column("promo_price", sa.Integer()))
    op.add_column("subscription_plans", sa.Column("promo_starts_at", sa.DateTime(timezone=True)))
    op.add_column("subscription_plans", sa.Column("promo_ends_at", sa.DateTime(timezone=True)))
    op.add_column("subscription_plans", sa.Column("archived_at", sa.DateTime(timezone=True)))
    op.create_check_constraint("subscription_plans_billing_period_check", "subscription_plans",
        "(billing_period = 'monthly' AND period_months = 1) OR (billing_period = 'annual' AND period_months = 12)")
    op.create_check_constraint("subscription_plans_promo_price_check", "subscription_plans",
        "promo_price IS NULL OR (promo_price > 0 AND promo_price <= monthly_price)")
    op.create_check_constraint("subscription_plans_promo_window_check", "subscription_plans",
        "promo_starts_at IS NULL OR promo_ends_at IS NULL OR promo_ends_at > promo_starts_at")
    op.add_column("subscriptions", sa.Column("plan_snapshot", sa.JSON()))
    op.add_column("subscription_payments", sa.Column("unit_price", sa.Integer()))
    op.add_column("subscription_payments", sa.Column("plan_snapshot", sa.JSON()))
    op.add_column("admin_audit_log", sa.Column("old_value", sa.JSON()))
    op.add_column("admin_audit_log", sa.Column("new_value", sa.JSON()))


def downgrade():
    op.drop_column("admin_audit_log", "new_value")
    op.drop_column("admin_audit_log", "old_value")
    op.drop_column("subscription_payments", "plan_snapshot")
    op.drop_column("subscription_payments", "unit_price")
    op.drop_column("subscriptions", "plan_snapshot")
    op.drop_constraint("subscription_plans_promo_window_check", "subscription_plans", type_="check")
    op.drop_constraint("subscription_plans_promo_price_check", "subscription_plans", type_="check")
    op.drop_constraint("subscription_plans_billing_period_check", "subscription_plans", type_="check")
    for name in ("archived_at", "promo_ends_at", "promo_starts_at", "promo_price",
                 "sort_order", "period_months", "billing_period", "description"):
        op.drop_column("subscription_plans", name)
