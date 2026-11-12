-- Store legal text in the service-only settings table. Access is mediated by
-- the backend: public clients can read the two documents, only Super Admin can edit.
ALTER TABLE public.platform_settings
  ALTER COLUMN value TYPE text;

ALTER TABLE public.platform_settings
  DROP CONSTRAINT IF EXISTS platform_settings_key_check;

ALTER TABLE public.platform_settings
  ADD CONSTRAINT platform_settings_key_check
  CHECK (key IN ('support_whatsapp_number', 'legal_terms_fr', 'legal_privacy_fr'));

COMMENT ON COLUMN public.platform_settings.value IS
  'Server-only platform settings and editable legal text; access is mediated by the backend API.';
