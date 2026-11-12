"""Allow audited Super Admin edits of public legal documents."""
from alembic import op
import sqlalchemy as sa


revision = "20261112100000_legal_admin"
down_revision = "20261109120000_delivery"
branch_labels = None
depends_on = None


def upgrade():
    op.alter_column("platform_settings", "value",
        existing_type=sa.String(length=255), type_=sa.Text(),
        existing_nullable=False)
    op.drop_constraint("platform_settings_key_check", "platform_settings",
        type_="check")
    op.create_check_constraint("platform_settings_key_check", "platform_settings",
        "key IN ('support_whatsapp_number', 'legal_terms_fr', 'legal_privacy_fr')")


def downgrade():
    bind = op.get_bind()
    has_legal_text = bind.execute(sa.text("""
        SELECT EXISTS (SELECT 1 FROM platform_settings
            WHERE key IN ('legal_terms_fr', 'legal_privacy_fr'))
    """)).scalar_one()
    if has_legal_text:
        raise RuntimeError(
            "Downgrade blocked: legal documents are stored; export and approve a retention plan first.")
    op.drop_constraint("platform_settings_key_check", "platform_settings",
        type_="check")
    op.create_check_constraint("platform_settings_key_check", "platform_settings",
        "key IN ('support_whatsapp_number')")
    op.alter_column("platform_settings", "value",
        existing_type=sa.Text(), type_=sa.String(length=255),
        existing_nullable=False)
