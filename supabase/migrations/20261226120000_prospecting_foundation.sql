INSERT INTO public.workspace_types(code, label, enabled)
VALUES ('prospecting', 'Prospection CIME', true)
ON CONFLICT (code) DO NOTHING;

CREATE TABLE public.prospecting_activities (
  id uuid PRIMARY KEY,
  workspace_id uuid NOT NULL UNIQUE REFERENCES public.workspaces(id) ON DELETE CASCADE,
  key varchar(48) NOT NULL UNIQUE,
  name varchar(120) NOT NULL,
  status varchar(16) NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft','active','paused')),
  language varchar(24) NOT NULL DEFAULT 'fr',
  target_profile json NOT NULL DEFAULT '{}',
  offers json NOT NULL DEFAULT '[]',
  source_urls json NOT NULL DEFAULT '[]',
  knowledge_text text NOT NULL DEFAULT '',
  daily_new_limit integer NOT NULL DEFAULT 10 CHECK (daily_new_limit BETWEEN 0 AND 1000),
  channel_label varchar(80) NOT NULL DEFAULT 'Non configuré',
  mode varchar(16) NOT NULL DEFAULT 'draft' CHECK (mode IN ('draft','limited')),
  role_labels json NOT NULL DEFAULT '{}',
  role_permissions json NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_prospecting_activities_workspace_id ON public.prospecting_activities(workspace_id);
CREATE INDEX ix_prospecting_activities_key ON public.prospecting_activities(key);

CREATE TABLE public.prospecting_leads (
  id uuid PRIMARY KEY,
  activity_id uuid NOT NULL REFERENCES public.prospecting_activities(id) ON DELETE CASCADE,
  created_by uuid NOT NULL REFERENCES public.profiles(id),
  assigned_to uuid REFERENCES public.profiles(id),
  name varchar(160) NOT NULL,
  phone varchar(24) NOT NULL,
  business_type varchar(100),
  city varchar(100),
  source varchar(300),
  source_url varchar(1000),
  contact_status varchar(20) NOT NULL DEFAULT 'unknown'
    CHECK (contact_status IN ('unknown','granted','opted_out')),
  contact_evidence text,
  pipeline_status varchar(24) NOT NULL DEFAULT 'new'
    CHECK (pipeline_status IN ('new','to_qualify','qualified','appointment','installed','customer','not_interested')),
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_prospecting_lead_activity_phone UNIQUE(activity_id, phone)
);
CREATE INDEX ix_prospecting_leads_activity_id ON public.prospecting_leads(activity_id);
CREATE INDEX ix_prospecting_leads_created_by ON public.prospecting_leads(created_by);
CREATE INDEX ix_prospecting_leads_assigned_to ON public.prospecting_leads(assigned_to);
CREATE INDEX ix_prospecting_leads_activity_assignment_updated
  ON public.prospecting_leads(activity_id, assigned_to, updated_at);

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

CREATE OR REPLACE FUNCTION private.has_workspace_permission(target_workspace uuid, required_permission text)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = ''
AS $$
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

CREATE OR REPLACE FUNCTION private.has_prospecting_permission(
  target_activity uuid, required_permission text
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, private
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.prospecting_activities a
    JOIN public.workspaces w ON w.id = a.workspace_id
    WHERE a.id = target_activity AND (
      w.owner_user_id = auth.uid()
      OR EXISTS (SELECT 1 FROM public.profiles p
        WHERE p.id = auth.uid() AND p.role = 'super_admin')
      OR EXISTS (
        SELECT 1 FROM public.workspace_members m
        WHERE m.workspace_id = w.id AND m.user_id = auth.uid() AND m.status = 'active'
          AND COALESCE((a.role_permissions::jsonb -> m.role) ? required_permission, false)
      )
    )
  )
$$;
REVOKE ALL ON FUNCTION private.has_prospecting_permission(uuid,text)
  FROM PUBLIC, anon, service_role;
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT EXECUTE ON FUNCTION private.has_prospecting_permission(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION private.is_cime_super_admin()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.profiles p
    WHERE p.id = auth.uid() AND p.role = 'super_admin')
$$;
REVOKE ALL ON FUNCTION private.is_cime_super_admin() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION private.is_cime_super_admin() TO authenticated;

ALTER TABLE public.prospecting_activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prospecting_activities FORCE ROW LEVEL SECURITY;
ALTER TABLE public.prospecting_leads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prospecting_leads FORCE ROW LEVEL SECURITY;

CREATE POLICY prospecting_activity_read ON public.prospecting_activities
  FOR SELECT TO authenticated
  USING (private.has_prospecting_permission(id, 'activity.read'));
CREATE POLICY prospecting_activity_manage ON public.prospecting_activities
  FOR UPDATE TO authenticated
  USING (private.is_cime_super_admin())
  WITH CHECK (private.is_cime_super_admin());
CREATE POLICY prospecting_lead_read ON public.prospecting_leads
  FOR SELECT TO authenticated
  USING (private.has_prospecting_permission(activity_id, 'leads.read_all') OR
    (private.has_prospecting_permission(activity_id, 'leads.read_assigned') AND assigned_to = auth.uid()));
CREATE POLICY prospecting_lead_insert ON public.prospecting_leads
  FOR INSERT TO authenticated
  WITH CHECK (private.has_prospecting_permission(activity_id, 'leads.create') AND
    (private.has_prospecting_permission(activity_id, 'leads.assign') OR
     assigned_to = auth.uid()));
CREATE POLICY prospecting_lead_update ON public.prospecting_leads
  FOR UPDATE TO authenticated
  USING (private.has_prospecting_permission(activity_id, 'leads.update_all') OR
    (private.has_prospecting_permission(activity_id, 'leads.update_assigned') AND assigned_to = auth.uid()))
  WITH CHECK (private.has_prospecting_permission(activity_id, 'leads.update_all') OR
    (private.has_prospecting_permission(activity_id, 'leads.update_assigned') AND assigned_to = auth.uid()));
CREATE POLICY prospecting_lead_delete ON public.prospecting_leads
  FOR DELETE TO authenticated
  USING (private.has_prospecting_permission(activity_id, 'leads.delete'));

REVOKE ALL ON public.prospecting_activities, public.prospecting_leads FROM anon;
GRANT SELECT, UPDATE ON public.prospecting_activities TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.prospecting_leads TO authenticated;
GRANT ALL ON public.prospecting_activities, public.prospecting_leads TO service_role;
