ALTER TABLE public.subscription_plans
  ADD COLUMN description text NOT NULL DEFAULT '',
  ADD COLUMN billing_period varchar(16) NOT NULL DEFAULT 'monthly',
  ADD COLUMN period_months integer NOT NULL DEFAULT 1,
  ADD COLUMN sort_order integer NOT NULL DEFAULT 100,
  ADD COLUMN promo_price integer,
  ADD COLUMN promo_starts_at timestamptz,
  ADD COLUMN promo_ends_at timestamptz,
  ADD COLUMN archived_at timestamptz,
  ADD CONSTRAINT subscription_plans_billing_period_check
    CHECK ((billing_period = 'monthly' AND period_months = 1)
        OR (billing_period = 'annual' AND period_months = 12)),
  ADD CONSTRAINT subscription_plans_promo_price_check
    CHECK (promo_price IS NULL OR (promo_price > 0 AND promo_price <= monthly_price)),
  ADD CONSTRAINT subscription_plans_promo_window_check
    CHECK (promo_starts_at IS NULL OR promo_ends_at IS NULL OR promo_ends_at > promo_starts_at);

ALTER TABLE public.subscriptions
  ADD COLUMN plan_snapshot jsonb;

ALTER TABLE public.subscription_payments
  ADD COLUMN unit_price integer,
  ADD COLUMN plan_snapshot jsonb;

ALTER TABLE public.admin_audit_log
  ADD COLUMN old_value jsonb,
  ADD COLUMN new_value jsonb;
