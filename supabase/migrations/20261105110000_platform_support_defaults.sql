-- Store platform-wide support configuration and initialize the approved seat policy.
-- No WhatsApp number is seeded: it must be supplied by the Super Administrator.
CREATE TABLE IF NOT EXISTS public.platform_settings (
  key text PRIMARY KEY CHECK (key IN ('support_whatsapp_number')),
  value varchar(255) NOT NULL,
  updated_by uuid REFERENCES public.profiles(id),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.platform_settings FORCE ROW LEVEL SECURITY;
REVOKE ALL ON public.platform_settings FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.platform_settings TO service_role;

INSERT INTO public.subscription_plans
  (code, label, description, monthly_price, billing_period, period_months, sort_order,
   max_products, max_operations_month, max_open_credits, history_days, voice_minutes,
   max_members, owner_counts_toward_member_limit, features, active)
VALUES
  ('basic', 'Basique', '', 3000, 'monthly', 1, 1, 25, 150, 15, 3650, 60, 2, true,
   '{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true}'::json, true),
  ('standard', 'Standard', '', 7500, 'monthly', 1, 2, 60, 500, 25, 3650, 160, 5, true,
   '{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true,"alerts":true,"full_debts":true,"detailed_pdf":true,"csv_export":true,"analytics":true}'::json, true),
  ('complete', 'Complet', '', 15000, 'monthly', 1, 3, 150, 1500, 50, 3650, 300, 10, true,
   '{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true,"alerts":true,"full_debts":true,"detailed_pdf":true,"csv_export":true,"analytics":true,"assistant_advanced":true,"forecasts":true,"anomalies":true}'::json, true)
ON CONFLICT (code) DO UPDATE SET
  max_members = COALESCE(subscription_plans.max_members, EXCLUDED.max_members),
  owner_counts_toward_member_limit = COALESCE(
    subscription_plans.owner_counts_toward_member_limit,
    EXCLUDED.owner_counts_toward_member_limit
  );

COMMENT ON TABLE public.platform_settings IS
  'Server-only platform settings. Values are managed by the backend Super Administrator API.';
