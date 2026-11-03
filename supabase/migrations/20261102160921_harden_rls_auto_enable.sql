-- Local preparation only; do not apply to the hosted project without a separate review.
-- Restrict the DDL helper if it exists. Keep the event trigger in place: the migration
-- explicitly enables RLS on application tables and this helper must not be callable by clients.
DO $$
BEGIN
  IF to_regprocedure('public.rls_auto_enable()') IS NOT NULL THEN
    EXECUTE 'REVOKE EXECUTE ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated, service_role';
  END IF;
END
$$;
