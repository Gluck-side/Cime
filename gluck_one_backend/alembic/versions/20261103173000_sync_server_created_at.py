"""Add server creation timestamps for offline synchronization."""
from alembic import op
import sqlalchemy as sa

revision = "20261103173000_sync_created_at"
down_revision = "0001_initial"
branch_labels = None
depends_on = None


def upgrade():
    for table in ("sales", "purchases", "expenses"):
        op.add_column(table, sa.Column("created_at", sa.DateTime(timezone=True),
            server_default=sa.func.now(), nullable=False))
    op.create_index("ix_products_user_updated_id", "products", ["user_id", "updated_at", "id"])
    op.create_index("ix_sales_user_created_id", "sales", ["user_id", "created_at", "id"])
    op.create_index("ix_purchases_user_created_id", "purchases", ["user_id", "created_at", "id"])
    op.create_index("ix_expenses_user_created_id", "expenses", ["user_id", "created_at", "id"])
    op.create_index("ix_sync_conflicts_user_status_created_id", "sync_conflicts",
        ["user_id", "status", "created_at", "id"])


def downgrade():
    for name, table in (
        ("ix_sync_conflicts_user_status_created_id", "sync_conflicts"),
        ("ix_expenses_user_created_id", "expenses"),
        ("ix_purchases_user_created_id", "purchases"),
        ("ix_sales_user_created_id", "sales"),
        ("ix_products_user_updated_id", "products"),
    ):
        op.drop_index(name, table_name=table)
    for table in ("expenses", "purchases", "sales"):
        op.drop_column(table, "created_at")
