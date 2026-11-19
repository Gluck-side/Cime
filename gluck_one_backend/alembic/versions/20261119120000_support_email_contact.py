"""Allow configuring a public support email contact."""
from alembic import op


revision = "20261119120000_support_email_contact"
down_revision = "20261117120000_plan_features"
branch_labels = None
depends_on = None


def upgrade():
    op.drop_constraint("platform_settings_key_check", "platform_settings",
        schema="public", type_="check")
    op.create_check_constraint(
        "platform_settings_key_check",
        "platform_settings",
        "key IN ('support_whatsapp_number', 'support_email', 'legal_terms_fr', "
        "'legal_privacy_fr', 'operation_cancellation_window_hours')",
        schema="public",
    )


def downgrade():
    # Retain support_email as an allowed setting if code is rolled back; this
    # avoids blocking or deleting an already configured public contact value.
    pass
