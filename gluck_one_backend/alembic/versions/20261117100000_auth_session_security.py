"""Add server-side revoked sessions and auth signup profile provisioning."""
from alembic import op
import sqlalchemy as sa


revision = "20261117100000_auth_sessions"
down_revision = "20261116160000_operation_cancellations"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "revoked_auth_sessions",
        sa.Column("session_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("revoked_at", sa.DateTime(timezone=True),
                  server_default=sa.func.now(), nullable=False),
        sa.PrimaryKeyConstraint("session_id"),
    )
    op.create_index("ix_revoked_auth_sessions_user_id", "revoked_auth_sessions", ["user_id"])
    op.create_index("ix_revoked_auth_sessions_expires_at", "revoked_auth_sessions", ["expires_at"])

    bind = op.get_bind()
    if (bind.dialect.name == "postgresql"
            and sa.inspect(bind).has_table("users", schema="auth")
            and sa.inspect(bind).has_schema("private")):
        op.execute(sa.text("""
            CREATE OR REPLACE FUNCTION private.provision_profile_after_auth_signup()
            RETURNS trigger
            LANGUAGE plpgsql
            SECURITY DEFINER
            SET search_path = ''
            AS $function$
            BEGIN
              INSERT INTO public.profiles(id, phone_number, role)
              VALUES (NEW.id, NULLIF(NEW.phone, ''), 'merchant'::public.profile_role)
              ON CONFLICT (id) DO NOTHING;
              RETURN NEW;
            END
            $function$
        """))
        op.execute(sa.text("""
            REVOKE ALL ON FUNCTION private.provision_profile_after_auth_signup()
              FROM PUBLIC, anon, authenticated, service_role
        """))
        op.execute(sa.text("""
            CREATE TRIGGER cime_provision_profile_after_auth_signup
            AFTER INSERT ON auth.users
            FOR EACH ROW EXECUTE FUNCTION private.provision_profile_after_auth_signup()
        """))


def downgrade():
    bind = op.get_bind()
    if bind.dialect.name == "postgresql" and sa.inspect(bind).has_table("users", schema="auth"):
        op.execute(sa.text("DROP TRIGGER IF EXISTS cime_provision_profile_after_auth_signup ON auth.users"))
        op.execute(sa.text("DROP FUNCTION IF EXISTS private.provision_profile_after_auth_signup()"))
    op.drop_index("ix_revoked_auth_sessions_expires_at", table_name="revoked_auth_sessions")
    op.drop_index("ix_revoked_auth_sessions_user_id", table_name="revoked_auth_sessions")
    op.drop_table("revoked_auth_sessions")
