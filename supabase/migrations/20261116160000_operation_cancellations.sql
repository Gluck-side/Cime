-- Preserve original records and account for stock returns and cash refunds.
ALTER TABLE public.sales ADD COLUMN cancelled_at timestamptz;
ALTER TABLE public.purchases ADD COLUMN cancelled_at timestamptz;

CREATE TABLE public.operation_cancellations (
    id uuid PRIMARY KEY,
    workspace_id uuid NOT NULL REFERENCES public.workspaces(id),
    operation_kind varchar(16) NOT NULL CHECK (operation_kind IN ('sale', 'purchase')),
    operation_id uuid NOT NULL,
    user_id uuid NOT NULL REFERENCES public.profiles(id),
    created_by uuid NOT NULL REFERENCES public.profiles(id),
    reason varchar(500) NOT NULL,
    refund_amount integer NOT NULL DEFAULT 0 CHECK (refund_amount >= 0),
    refund_method public.payment_method,
    refund_note varchar(240),
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT uq_operation_cancellation_scope UNIQUE (workspace_id, operation_kind, operation_id)
);

CREATE INDEX ix_operation_cancellations_workspace_created
    ON public.operation_cancellations(workspace_id, created_at DESC);

ALTER TABLE public.platform_settings
    DROP CONSTRAINT IF EXISTS platform_settings_key_check;
ALTER TABLE public.platform_settings
    ADD CONSTRAINT platform_settings_key_check
    CHECK (key IN (
        'support_whatsapp_number',
        'legal_terms_fr',
        'legal_privacy_fr',
        'operation_cancellation_window_hours'
    ));

INSERT INTO public.platform_settings (key, value)
VALUES ('operation_cancellation_window_hours', '10')
ON CONFLICT (key) DO NOTHING;

ALTER TABLE public.operation_cancellations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.operation_cancellations FORCE ROW LEVEL SECURITY;
REVOKE ALL ON public.operation_cancellations FROM anon, authenticated;
GRANT ALL ON public.operation_cancellations TO service_role;

COMMENT ON TABLE public.operation_cancellations IS
    'Audit trail for sale/purchase cancellations; refund_amount records the amount the user says was actually transferred.';
