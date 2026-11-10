"""Add the Basic delivery workspace domain."""
from alembic import op
import sqlalchemy as sa


revision = "20261109120000_delivery"
down_revision = "20261108120000_marketplace"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""INSERT INTO workspace_types(code, label, enabled)
        VALUES ('delivery', 'Livraison', true)
        ON CONFLICT (code) DO UPDATE SET label = EXCLUDED.label""")
    op.drop_constraint("workspace_domain_records_domain_check",
                       "workspace_domain_records", type_="check")
    op.create_check_constraint("workspace_domain_records_domain_check",
        "workspace_domain_records",
        "domain IN ('family','business','association','agriculture','livestock','restaurant','hospitality','import_export','delivery')")


def downgrade():
    bind = op.get_bind()
    has_data = bind.execute(sa.text("""
        SELECT EXISTS (SELECT 1 FROM workspaces WHERE workspace_type = 'delivery')
            OR EXISTS (SELECT 1 FROM workspace_domain_records WHERE domain = 'delivery')
    """)).scalar_one()
    if has_data:
        raise RuntimeError(
            "Downgrade blocked: delivery workspaces or records exist; export and approve a retention plan first.")
    op.drop_constraint("workspace_domain_records_domain_check",
                       "workspace_domain_records", type_="check")
    op.create_check_constraint("workspace_domain_records_domain_check",
        "workspace_domain_records",
        "domain IN ('family','business','association','agriculture','livestock','restaurant','hospitality','import_export')")
    op.execute("DELETE FROM workspace_types WHERE code = 'delivery'")
