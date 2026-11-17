-- P0 auth hardening. Local migration only; do not apply to a remote project
-- until staging SQL access and the target project have been independently checked.
CREATE TABLE public.revoked_auth_sessions (
  session_id uuid PRIMARY KEY,
  user_id uuid NOT NULL,
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);
CREATE INDEX ix_revoked_auth_sessions_user_id
  ON public.revoked_auth_sessions(user_id);
CREATE INDEX ix_revoked_auth_sessions_expires_at
  ON public.revoked_auth_sessions(expires_at);
ALTER TABLE public.revoked_auth_sessions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.revoked_auth_sessions FROM PUBLIC, anon, authenticated, service_role;

-- Profile creation occurs once, when Supabase Auth creates the identity.
-- A later deleted/missing profile is not reconstructed by an API request.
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
$function$;
REVOKE ALL ON FUNCTION private.provision_profile_after_auth_signup()
  FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER cime_provision_profile_after_auth_signup
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION private.provision_profile_after_auth_signup();
