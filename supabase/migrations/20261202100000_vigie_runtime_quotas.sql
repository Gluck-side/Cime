-- Add server-managed VIGIE request limits and a privacy-minimal usage ledger.
-- Existing provider credentials remain exclusively in backend environment variables.

ALTER TABLE public.subscription_plans
    ADD COLUMN IF NOT EXISTS vigie_quotas json NOT NULL DEFAULT '{}'::json;

CREATE TABLE IF NOT EXISTS public.vigie_runtime_config (
    id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    enabled boolean NOT NULL DEFAULT false,
    provider varchar(40) NOT NULL DEFAULT 'local_rules'
        CHECK (provider IN ('local_rules', 'cloudflare_workers_ai')),
    model varchar(120) NOT NULL DEFAULT '@cf/qwen/qwen3.8-27b',
    global_text_daily integer NOT NULL DEFAULT 0 CHECK (global_text_daily >= 0),
    global_text_monthly integer NOT NULL DEFAULT 0 CHECK (global_text_monthly >= 0),
    updated_by uuid REFERENCES public.profiles(id),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.vigie_usage_events (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id uuid NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
    modality varchar(12) NOT NULL DEFAULT 'text' CHECK (modality = 'text'),
    provider varchar(40) NOT NULL,
    status varchar(16) NOT NULL DEFAULT 'started'
        CHECK (status IN ('started', 'succeeded', 'failed')),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ix_vigie_usage_workspace_created
    ON public.vigie_usage_events (workspace_id, created_at);
CREATE INDEX IF NOT EXISTS ix_vigie_usage_global_created
    ON public.vigie_usage_events (created_at);

INSERT INTO public.vigie_runtime_config (id) VALUES (1)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.vigie_runtime_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vigie_usage_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.vigie_runtime_config FROM anon, authenticated;
REVOKE ALL ON TABLE public.vigie_usage_events FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vigie_runtime_config TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vigie_usage_events TO service_role;
