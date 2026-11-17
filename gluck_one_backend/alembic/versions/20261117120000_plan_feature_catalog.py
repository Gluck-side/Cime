"""Disable unimplemented features in commercial plan defaults."""
from alembic import op
import sqlalchemy as sa


revision = "20261117120000_plan_features"
down_revision = "20261117100000_auth_sessions"
branch_labels = None
depends_on = None


def upgrade():
    op.execute(sa.text("""
        UPDATE subscription_plans
        SET features = (COALESCE(features, '{}'::json)::jsonb ||
            '{"weekly_chart":false}'::jsonb)::json
        WHERE code = 'discovery'
    """))
    op.execute(sa.text("""
        UPDATE subscription_plans
        SET features = (COALESCE(features, '{}'::json)::jsonb ||
            '{"weekly_chart":false,"rankings":false,"image_export":false}'::jsonb)::json
        WHERE code = 'basic'
    """))
    op.execute(sa.text("""
        UPDATE subscription_plans
        SET features = (COALESCE(features, '{}'::json)::jsonb ||
            '{"weekly_chart":false,"rankings":false,"image_export":false,
              "alerts":false,"csv_export":false,"analytics":false}'::jsonb)::json
        WHERE code IN ('standard', 'complete')
    """))


def downgrade():
    # Keep these rights disabled on downgrade; re-enabling unimplemented
    # features would silently restore commercial access to unfinished flows.
    pass
