-- Per-user delegated permissions for the private CIME Admin application.
-- The API mediates every grant; browser/mobile Supabase roles have no table access.
CREATE TABLE IF NOT EXISTS public.admin_permission_grants (
    user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    permission_key varchar(64) NOT NULL,
    granted_by uuid NOT NULL REFERENCES public.profiles(id),
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT admin_permission_grants_pkey PRIMARY KEY (user_id, permission_key),
    CONSTRAINT admin_permission_grants_key_check CHECK (permission_key IN (
        'dashboard.read', 'integrations.read', 'payment_provider.read',
        'users.read', 'users.auth_support', 'workspaces.read',
        'subscriptions.read', 'subscriptions.manage', 'plans.read', 'plans.manage',
        'payments.read', 'payments.review', 'audit.read', 'platform.read',
        'legal_documents.manage', 'support_contact.manage',
        'activity_settings.manage'
    ))
);

ALTER TABLE public.admin_permission_grants ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.admin_permission_grants FROM anon, authenticated;
GRANT ALL ON public.admin_permission_grants TO service_role;

COMMENT ON TABLE public.admin_permission_grants IS
  'Delegated CIME Admin permissions; managed only by the authenticated Super Admin through the backend.';
