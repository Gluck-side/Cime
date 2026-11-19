"""Record reversible sale and purchase cancellations."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "20261116160000_operation_cancellations"
down_revision = "20261116150000_sale_payments"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("sales", sa.Column("cancelled_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column("purchases", sa.Column("cancelled_at", sa.DateTime(timezone=True), nullable=True))
    op.create_table(
        "operation_cancellations",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("workspace_id", sa.Uuid(), nullable=False),
        sa.Column("operation_kind", sa.String(length=16), nullable=False),
        sa.Column("operation_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("reason", sa.String(length=500), nullable=False),
        sa.Column("refund_amount", sa.Integer(), server_default="0", nullable=False),
        sa.Column("refund_method", postgresql.ENUM(
            "cash", "orange_money", "moov_money", "telecel_money", "other",
            name="payment_method", create_type=False), nullable=True),
        sa.Column("refund_note", sa.String(length=240), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("operation_kind IN ('sale', 'purchase')",
            name="operation_cancellations_kind_check"),
        sa.CheckConstraint("refund_amount >= 0",
            name="operation_cancellations_refund_nonnegative"),
        sa.ForeignKeyConstraint(["workspace_id"], ["workspaces.id"]),
        sa.ForeignKeyConstraint(["user_id"], ["profiles.id"]),
        sa.ForeignKeyConstraint(["created_by"], ["profiles.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("workspace_id", "operation_kind", "operation_id",
            name="uq_operation_cancellation_scope"),
    )
    op.create_index("ix_operation_cancellations_workspace_created",
        "operation_cancellations", ["workspace_id", "created_at"])
    op.execute(sa.text("""
        ALTER TABLE public.platform_settings
        DROP CONSTRAINT IF EXISTS platform_settings_key_check
    """))
    op.create_check_constraint(
        "platform_settings_key_check",
        "platform_settings",
        "key IN ('support_whatsapp_number', 'legal_terms_fr', 'legal_privacy_fr', "
        "'operation_cancellation_window_hours')",
        schema="public",
    )
    op.execute(sa.text("""
        INSERT INTO public.platform_settings (key, value)
        VALUES ('operation_cancellation_window_hours', '10')
        ON CONFLICT (key) DO NOTHING
    """))


def downgrade():
    op.execute(sa.text("""
        DELETE FROM public.platform_settings
        WHERE key = 'operation_cancellation_window_hours' AND value = '10'
    """))
    op.drop_index("ix_operation_cancellations_workspace_created",
                  table_name="operation_cancellations")
    op.drop_table("operation_cancellations")
    op.drop_column("purchases", "cancelled_at")
    op.drop_column("sales", "cancelled_at")
