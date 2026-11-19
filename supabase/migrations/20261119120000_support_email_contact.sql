-- Allow the Super Administrator to configure a public support e-mail address.
-- Existing contact values and all other platform settings remain untouched.
ALTER TABLE public.platform_settings
    DROP CONSTRAINT IF EXISTS platform_settings_key_check;

ALTER TABLE public.platform_settings
    ADD CONSTRAINT platform_settings_key_check
    CHECK (key IN (
        'support_whatsapp_number',
        'support_email',
        'legal_terms_fr',
        'legal_privacy_fr',
        'operation_cancellation_window_hours'
    ));
