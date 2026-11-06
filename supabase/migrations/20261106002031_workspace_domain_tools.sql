-- Workspace-scoped operational tools. The backend validates typed JSON payloads
-- and references before persistence; client roles receive no direct table grants.
CREATE TABLE public.workspace_domain_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id uuid NOT NULL REFERENCES public.workspaces(id),
  created_by uuid NOT NULL REFERENCES public.profiles(id),
  domain varchar(24) NOT NULL CHECK (
    domain IN ('family','business','agriculture','livestock','restaurant','hospitality','import_export')
  ),
  record_type varchar(48) NOT NULL,
  title varchar(160) NOT NULL,
  occurred_at timestamptz,
  data json NOT NULL DEFAULT '{}'::json,
  idempotency_key uuid,
  revision integer NOT NULL DEFAULT 1 CHECK (revision >= 1),
  archived boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_workspace_domain_record_idempotency UNIQUE (workspace_id, idempotency_key),
  CONSTRAINT workspace_domain_records_data_object CHECK (json_typeof(data) = 'object')
);

CREATE INDEX ix_workspace_domain_records_scope
  ON public.workspace_domain_records(workspace_id, domain, record_type, archived, created_at DESC);
CREATE INDEX ix_workspace_domain_records_workspace_occurred
  ON public.workspace_domain_records(workspace_id, occurred_at);
CREATE INDEX ix_workspace_domain_records_created_by
  ON public.workspace_domain_records(created_by);

ALTER TABLE public.workspace_domain_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_domain_records FORCE ROW LEVEL SECURITY;

CREATE POLICY workspace_domain_records_read
  ON public.workspace_domain_records FOR SELECT TO authenticated
  USING (private.has_workspace_permission(workspace_id, 'workspace.read'));
CREATE POLICY workspace_domain_records_insert
  ON public.workspace_domain_records FOR INSERT TO authenticated
  WITH CHECK (private.has_workspace_permission(workspace_id, 'workspace.settings.manage'));
CREATE POLICY workspace_domain_records_update
  ON public.workspace_domain_records FOR UPDATE TO authenticated
  USING (private.has_workspace_permission(workspace_id, 'workspace.settings.manage'))
  WITH CHECK (private.has_workspace_permission(workspace_id, 'workspace.settings.manage'));

-- GLUCK ONE currently writes through its authenticated FastAPI/PostgreSQL layer.
-- The Supabase Data API must not bypass the backend's typed validation or audit rules.
REVOKE ALL ON public.workspace_domain_records FROM PUBLIC, anon, authenticated;
