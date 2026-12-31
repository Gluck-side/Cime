"""Add persistent in-app announcements and read receipts."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "20261231120000_admin_announcements"
down_revision = "20261217100000_order_workflows"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "in_app_announcements",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column("title", sa.String(length=120), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column("kind", sa.String(length=16), server_default="info", nullable=False),
        sa.Column("created_by", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("archived_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint("kind IN ('info','update','maintenance')",
                           name="in_app_announcements_kind_check"),
        sa.ForeignKeyConstraint(["created_by"], ["profiles.id"]),
    )
    op.create_index("ix_in_app_announcements_feed", "in_app_announcements",
                    ["archived_at", "created_at"])
    op.create_table(
        "in_app_announcement_reads",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("announcement_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("read_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["profiles.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["announcement_id"], ["in_app_announcements.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("user_id", "announcement_id"),
    )
    # Mobile and Super Admin clients use the authenticated FastAPI layer only.
    # Direct Supabase client access to these tables remains closed.
    op.execute("ALTER TABLE in_app_announcements ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE in_app_announcement_reads ENABLE ROW LEVEL SECURITY")


def downgrade():
    bind = op.get_bind()
    exists = bind.execute(sa.text(
        "SELECT EXISTS (SELECT 1 FROM in_app_announcements)"
    )).scalar_one()
    if exists:
        raise RuntimeError("Downgrade blocked: preserve published announcement history.")
    op.drop_table("in_app_announcement_reads")
    op.drop_index("ix_in_app_announcements_feed", table_name="in_app_announcements")
    op.drop_table("in_app_announcements")
