"""Add server-side PayDunya enable/disable control for new checkout intents."""
from alembic import op
import sqlalchemy as sa


revision = "20261106_payment_provider"
down_revision = "20261105_platform_support"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "payment_provider_settings",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("provider", sa.String(length=24), nullable=False, server_default="paydunya"),
        sa.Column("enabled", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("updated_by", sa.Uuid(), sa.ForeignKey("profiles.id"), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False,
                  server_default=sa.func.now()),
        sa.CheckConstraint("id = 1", name="payment_provider_settings_singleton_check"),
        sa.CheckConstraint("provider = 'paydunya'", name="payment_provider_settings_provider_check"),
    )
    op.execute(sa.text("""
        INSERT INTO payment_provider_settings (id, provider, enabled)
        VALUES (1, 'paydunya', true)
    """))


def downgrade():
    raise RuntimeError(
        "Revertir le contrôle PayDunya requiert une procédure de retour arrière revue "
        "pour éviter de réactiver silencieusement les paiements."
    )
