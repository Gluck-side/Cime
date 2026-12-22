"""Initial GLUCK ONE tables and RLS policies."""
from pathlib import Path
from alembic import op
import sqlalchemy as sa

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None

def upgrade():
    project_root = Path(__file__).resolve().parents[3]
    sql_path = project_root / "database" / "migrations" / "0001_initial.sql"
    for statement in sql_path.read_text(encoding="utf-8").split(";"):
        if statement.strip():
            # The source migration contains JSON literals such as `"offline":true`.
            # SQLAlchemy's text() parser treats the colon as a bind marker, which
            # breaks both online execution and `alembic upgrade --sql`. Escape
            # JSON boolean separators before passing the statement to Alembic.
            statement = statement.replace(":true", r"\:true").replace(":false", r"\:false")
            op.execute(statement)

def downgrade():
    bind = op.get_bind()
    for table in ("sync_conflicts", "admin_audit_log", "subscription_payments", "subscriptions", "subscription_plans", "expenses", "stock_movements", "purchase_items", "purchases", "sale_items", "sales", "products", "profiles"):
        bind.exec_driver_sql(f"DROP TABLE IF EXISTS {table} CASCADE")
    bind.exec_driver_sql("DROP TYPE IF EXISTS payment_method CASCADE")
    bind.exec_driver_sql("DROP TYPE IF EXISTS payment_status CASCADE")
    bind.exec_driver_sql("DROP TYPE IF EXISTS subscription_status CASCADE")
    bind.exec_driver_sql("DROP TYPE IF EXISTS profile_role CASCADE")
