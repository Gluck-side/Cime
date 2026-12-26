"""Add activity-scoped CIME prospecting CRM tables and row policies."""
from alembic import op
import sqlalchemy as sa


revision = "20261226120000_prospecting"
down_revision = "20261217100000_order_workflows"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("INSERT INTO workspace_types(code,label,enabled) VALUES ('prospecting','Prospection CIME',true) ON CONFLICT (code) DO NOTHING")
    op.create_table("prospecting_activities",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("workspace_id", sa.Uuid(), nullable=False),
        sa.Column("key", sa.String(length=48), nullable=False),
        sa.Column("name", sa.String(length=120), nullable=False),
        sa.Column("status", sa.String(length=16), server_default="draft", nullable=False),
        sa.Column("language", sa.String(length=24), server_default="fr", nullable=False),
        sa.Column("target_profile", sa.JSON(), server_default=sa.text("'{}'"), nullable=False),
        sa.Column("offers", sa.JSON(), server_default=sa.text("'[]'"), nullable=False),
        sa.Column("source_urls", sa.JSON(), server_default=sa.text("'[]'"), nullable=False),
        sa.Column("knowledge_text", sa.Text(), server_default="", nullable=False),
        sa.Column("daily_new_limit", sa.Integer(), server_default="10", nullable=False),
        sa.Column("channel_label", sa.String(length=80), server_default="Non configuré", nullable=False),
        sa.Column("mode", sa.String(length=16), server_default="draft", nullable=False),
        sa.Column("role_labels", sa.JSON(), server_default=sa.text("'{}'"), nullable=False),
        sa.Column("role_permissions", sa.JSON(), server_default=sa.text("'{}'"), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(["workspace_id"], ["workspaces.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("workspace_id", name="uq_prospecting_activity_workspace"),
        sa.UniqueConstraint("key", name="uq_prospecting_activity_key"),
        sa.CheckConstraint("status IN ('draft','active','paused')", name="prospecting_activity_status_check"),
        sa.CheckConstraint("mode IN ('draft','limited')", name="prospecting_activity_mode_check"),
        sa.CheckConstraint("daily_new_limit BETWEEN 0 AND 1000", name="prospecting_activity_daily_limit_check"))
    op.create_index("ix_prospecting_activities_workspace_id", "prospecting_activities", ["workspace_id"])
    op.create_index("ix_prospecting_activities_key", "prospecting_activities", ["key"])
    op.create_table("prospecting_leads",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("activity_id", sa.Uuid(), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("assigned_to", sa.Uuid(), nullable=True),
        sa.Column("name", sa.String(length=160), nullable=False),
        sa.Column("phone", sa.String(length=24), nullable=False),
        sa.Column("business_type", sa.String(length=100), nullable=True),
        sa.Column("city", sa.String(length=100), nullable=True),
        sa.Column("source", sa.String(length=300), nullable=True),
        sa.Column("source_url", sa.String(length=1000), nullable=True),
        sa.Column("contact_status", sa.String(length=20), server_default="unknown", nullable=False),
        sa.Column("contact_evidence", sa.Text(), nullable=True),
        sa.Column("pipeline_status", sa.String(length=24), server_default="new", nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(["activity_id"], ["prospecting_activities.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["created_by"], ["profiles.id"]),
        sa.ForeignKeyConstraint(["assigned_to"], ["profiles.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("activity_id", "phone", name="uq_prospecting_lead_activity_phone"),
        sa.CheckConstraint("contact_status IN ('unknown','granted','opted_out')", name="prospecting_lead_contact_status_check"),
        sa.CheckConstraint("pipeline_status IN ('new','to_qualify','qualified','appointment','installed','customer','not_interested')", name="prospecting_lead_pipeline_status_check"))
    op.create_index("ix_prospecting_leads_activity_id", "prospecting_leads", ["activity_id"])
    op.create_index("ix_prospecting_leads_created_by", "prospecting_leads", ["created_by"])
    op.create_index("ix_prospecting_leads_assigned_to", "prospecting_leads", ["assigned_to"])
    op.create_index("ix_prospecting_leads_activity_assignment_updated", "prospecting_leads", ["activity_id", "assigned_to", "updated_at"])
    op.execute("""
    CREATE OR REPLACE FUNCTION private.keep_prospecting_opt_out()
    RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
    BEGIN
      IF OLD.contact_status = 'opted_out' AND NEW.contact_status <> 'opted_out' THEN
        RAISE EXCEPTION 'A prospect opt-out cannot be reversed';
      END IF;
      RETURN NEW;
    END
    $$;
    REVOKE ALL ON FUNCTION private.keep_prospecting_opt_out() FROM PUBLIC, anon, authenticated, service_role;
    CREATE TRIGGER prospecting_lead_opt_out_guard
      BEFORE UPDATE OF contact_status ON public.prospecting_leads
      FOR EACH ROW EXECUTE FUNCTION private.keep_prospecting_opt_out();
    """)
    _create_row_security()


def _create_row_security():
    op.execute("""
    CREATE OR REPLACE FUNCTION private.has_workspace_permission(target_workspace uuid, required_permission text)
    RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
      SELECT EXISTS (
        SELECT 1 FROM public.workspaces w
        WHERE w.id = target_workspace AND w.owner_user_id = auth.uid()
      ) OR EXISTS (
        SELECT 1 FROM public.workspace_members m
        JOIN public.workspaces w ON w.id = m.workspace_id
        LEFT JOIN public.prospecting_activities a ON a.workspace_id = w.id
        WHERE m.workspace_id = target_workspace AND m.user_id = auth.uid() AND m.status = 'active'
          AND (
            (w.workspace_type = 'prospecting' AND
              COALESCE((a.role_permissions::jsonb -> m.role) ?
                CASE required_permission
                  WHEN 'workspace.read' THEN 'activity.read'
                  WHEN 'workspace.members.read' THEN 'team.read'
                  WHEN 'workspace.members.manage' THEN 'team.manage'
                  WHEN 'workspace.settings.manage' THEN 'settings.manage'
                  ELSE '__not_granted__'
                END, false))
            OR
            (w.workspace_type <> 'prospecting' AND EXISTS (
              SELECT 1 FROM public.workspace_role_permissions rp
              WHERE rp.role = m.role AND rp.allowed AND rp.permission_key = required_permission
            ))
          )
      )
    $$;
    CREATE OR REPLACE FUNCTION private.has_prospecting_permission(target_activity uuid, required_permission text)
    RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, private AS $$
      SELECT EXISTS (
        SELECT 1 FROM public.prospecting_activities a
        JOIN public.workspaces w ON w.id = a.workspace_id
        WHERE a.id = target_activity AND (
          w.owner_user_id = auth.uid()
          OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'super_admin')
          OR EXISTS (
            SELECT 1 FROM public.workspace_members m
            WHERE m.workspace_id = w.id AND m.user_id = auth.uid() AND m.status = 'active'
              AND COALESCE((a.role_permissions::jsonb -> m.role) ? required_permission, false)
          )
        )
      )
    $$;
    REVOKE ALL ON FUNCTION private.has_prospecting_permission(uuid,text) FROM PUBLIC, anon, service_role;
    GRANT USAGE ON SCHEMA private TO authenticated;
    GRANT EXECUTE ON FUNCTION private.has_prospecting_permission(uuid,text) TO authenticated;
    CREATE OR REPLACE FUNCTION private.is_cime_super_admin()
    RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
      SELECT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'super_admin')
    $$;
    REVOKE ALL ON FUNCTION private.is_cime_super_admin() FROM PUBLIC, anon, service_role;
    GRANT EXECUTE ON FUNCTION private.is_cime_super_admin() TO authenticated;
    ALTER TABLE public.prospecting_activities ENABLE ROW LEVEL SECURITY;
    ALTER TABLE public.prospecting_activities FORCE ROW LEVEL SECURITY;
    ALTER TABLE public.prospecting_leads ENABLE ROW LEVEL SECURITY;
    ALTER TABLE public.prospecting_leads FORCE ROW LEVEL SECURITY;
    CREATE POLICY prospecting_activity_read ON public.prospecting_activities FOR SELECT TO authenticated
      USING (private.has_prospecting_permission(id, 'activity.read'));
    CREATE POLICY prospecting_activity_manage ON public.prospecting_activities FOR UPDATE TO authenticated
      USING (private.is_cime_super_admin())
      WITH CHECK (private.is_cime_super_admin());
    CREATE POLICY prospecting_lead_read ON public.prospecting_leads FOR SELECT TO authenticated
      USING (private.has_prospecting_permission(activity_id, 'leads.read_all') OR
        (private.has_prospecting_permission(activity_id, 'leads.read_assigned') AND assigned_to = auth.uid()));
    CREATE POLICY prospecting_lead_insert ON public.prospecting_leads FOR INSERT TO authenticated
      WITH CHECK (private.has_prospecting_permission(activity_id, 'leads.create') AND
        (private.has_prospecting_permission(activity_id, 'leads.assign') OR
         assigned_to = auth.uid()));
    CREATE POLICY prospecting_lead_update ON public.prospecting_leads FOR UPDATE TO authenticated
      USING (private.has_prospecting_permission(activity_id, 'leads.update_all') OR
        (private.has_prospecting_permission(activity_id, 'leads.update_assigned') AND assigned_to = auth.uid()))
      WITH CHECK (private.has_prospecting_permission(activity_id, 'leads.update_all') OR
        (private.has_prospecting_permission(activity_id, 'leads.update_assigned') AND assigned_to = auth.uid()));
    CREATE POLICY prospecting_lead_delete ON public.prospecting_leads FOR DELETE TO authenticated
      USING (private.has_prospecting_permission(activity_id, 'leads.delete'));
    REVOKE ALL ON public.prospecting_activities, public.prospecting_leads FROM anon;
    GRANT SELECT, UPDATE ON public.prospecting_activities TO authenticated;
    GRANT SELECT, INSERT, UPDATE, DELETE ON public.prospecting_leads TO authenticated;
    GRANT ALL ON public.prospecting_activities, public.prospecting_leads TO service_role;
    """)


def downgrade():
    raise RuntimeError("La migration de prospection contient des données CRM : sauvegarder et planifier une migration de retour manuelle.")
