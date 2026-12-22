"""Add fail-closed member quotas and invitation lifecycle constraints."""
from alembic import op
import sqlalchemy as sa


revision = "20261104_workspace_invites"
down_revision = "20261103_workspaces"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("subscription_plans", sa.Column("max_members", sa.Integer(), nullable=True))
    op.add_column("subscription_plans", sa.Column("owner_counts_toward_member_limit", sa.Boolean(), nullable=True))
    op.create_check_constraint("subscription_plans_max_members_check", "subscription_plans",
        "max_members IS NULL OR (max_members >= 1 AND owner_counts_toward_member_limit IS NOT NULL)")
    op.add_column("workspace_invitations", sa.Column("target_key", sa.String(340), nullable=True))
    op.execute("""UPDATE workspace_invitations SET target_key =
        CASE WHEN email IS NOT NULL THEN lower(trim(email)) ELSE trim(phone_number) END""")
    op.alter_column("workspace_invitations", "target_key", nullable=False)
    op.create_check_constraint("workspace_invitation_status_check", "workspace_invitations",
        "status IN ('pending','accepted','rejected','expired','revoked')")
    op.create_index("uq_workspace_invitation_pending_target", "workspace_invitations",
        ["workspace_id", "target_key"], unique=True,
        postgresql_where=sa.text("status = 'pending'"),
        sqlite_where=sa.text("status = 'pending'"))


def downgrade():
    op.drop_index("uq_workspace_invitation_pending_target", table_name="workspace_invitations")
    op.drop_constraint("workspace_invitation_status_check", "workspace_invitations", type_="check")
    op.drop_column("workspace_invitations", "target_key")
    op.drop_constraint("subscription_plans_max_members_check", "subscription_plans", type_="check")
    op.drop_column("subscription_plans", "owner_counts_toward_member_limit")
    op.drop_column("subscription_plans", "max_members")
