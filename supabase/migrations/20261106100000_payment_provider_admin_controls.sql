-- Persist the Super Administrator's PayDunya toggle for new checkout intents.
-- Credentials and merchant-specific payment-method availability stay server-side.
CREATE TABLE IF NOT EXISTS public.payment_provider_settings (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  provider varchar(24) NOT NULL DEFAULT 'paydunya' CHECK (provider = 'paydunya'),
  enabled boolean NOT NULL DEFAULT true,
  updated_by uuid REFERENCES public.profiles(id),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.payment_provider_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_provider_settings FORCE ROW LEVEL SECURITY;
REVOKE ALL ON public.payment_provider_settings FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.payment_provider_settings TO service_role;

INSERT INTO public.payment_provider_settings (id, provider, enabled)
VALUES (1, 'paydunya', true)
ON CONFLICT (id) DO NOTHING;

COMMENT ON TABLE public.payment_provider_settings IS
  'Server-only operational switch for the PayDunya Sandbox checkout. Provider secrets stay in the backend secret store.';
