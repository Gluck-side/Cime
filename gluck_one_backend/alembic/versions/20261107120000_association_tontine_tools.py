"""Add the Basic association and tontine workspace domain."""
from alembic import op
import sqlalchemy as sa


revision = "20261107120000_association_tools"
down_revision = "20261105234636_workspace_domain_tools"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""INSERT INTO workspace_types(code, label, enabled)
        VALUES ('association', 'Association / tontine', true)
        ON CONFLICT (code) DO UPDATE SET label = EXCLUDED.label""")
    op.drop_constraint("workspace_domain_records_domain_check",
                       "workspace_domain_records", type_="check")
    op.create_check_constraint("workspace_domain_records_domain_check",
        "workspace_domain_records",
        "domain IN ('family','business','association','agriculture','livestock','restaurant','hospitality','import_export')")


def downgrade():
    bind = op.get_bind()
    has_data = bind.execute(sa.text("""
        SELECT EXISTS (SELECT 1 FROM workspaces WHERE workspace_type = 'association')
            OR EXISTS (SELECT 1 FROM workspace_domain_records WHERE domain = 'association')
    """)).scalar_one()
    if has_data:
        raise RuntimeError(
            "Downgrade blocked: association workspaces or records exist; export and approve a retention plan first.")
    op.drop_constraint("workspace_domain_records_domain_check",
                       "workspace_domain_records", type_="check")
    op.create_check_constraint("workspace_domain_records_domain_check",
        "workspace_domain_records",
        "domain IN ('family','business','agriculture','livestock','restaurant','hospitality','import_export')")
    op.execute("DELETE FROM workspace_types WHERE code = 'association'")
