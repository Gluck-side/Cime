"""Track initial and later payments against a customer sale."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "20261116150000_sale_payments"
down_revision = "20261116140000_admin_access"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "sale_payments",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("workspace_id", sa.Uuid(), nullable=False),
        sa.Column("sale_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("operation_id", sa.Uuid(), nullable=False),
        sa.Column("amount", sa.Integer(), nullable=False),
        sa.Column("payment_method", postgresql.ENUM(
            "cash", "orange_money", "moov_money", "telecel_money", "other",
            name="payment_method", create_type=False), nullable=False),
        sa.Column("note", sa.String(length=240), nullable=True),
        sa.Column("paid_at", sa.DateTime(timezone=True),
                  server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("amount > 0", name="sale_payments_amount_positive"),
        sa.ForeignKeyConstraint(["created_by"], ["profiles.id"]),
        sa.ForeignKeyConstraint(["user_id"], ["profiles.id"]),
        sa.ForeignKeyConstraint(["workspace_id"], ["workspaces.id"]),
        sa.ForeignKeyConstraint(["sale_id", "workspace_id"],
            ["sales.id", "sales.workspace_id"], ondelete="CASCADE",
            name="sale_payments_sale_workspace_fk"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("workspace_id", "operation_id",
            name="uq_sale_payments_workspace_operation"),
    )
    op.create_index("ix_sale_payments_workspace_paid_at", "sale_payments",
                    ["workspace_id", "paid_at", "id"])
    op.execute(sa.text("""
        INSERT INTO sale_payments
            (id, workspace_id, sale_id, user_id, created_by, operation_id,
             amount, payment_method, note, paid_at)
        SELECT gen_random_uuid(), workspace_id, id, user_id,
               COALESCE(created_by, user_id), operation_id, amount_paid,
               payment_method, 'Règlement initial historique (reprise du solde)', occurred_at
        FROM sales
        WHERE amount_paid > 0
    """))


def downgrade():
    op.drop_index("ix_sale_payments_workspace_paid_at", table_name="sale_payments")
    op.drop_table("sale_payments")
