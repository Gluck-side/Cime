-- Track amounts received at sale time and later customer installments.
-- All writes are authorized by the CIME API; clients cannot access this ledger directly.
CREATE TABLE public.sale_payments (
    id uuid PRIMARY KEY,
    workspace_id uuid NOT NULL REFERENCES public.workspaces(id),
    sale_id uuid NOT NULL,
    user_id uuid NOT NULL REFERENCES public.profiles(id),
    created_by uuid NOT NULL REFERENCES public.profiles(id),
    operation_id uuid NOT NULL,
    amount integer NOT NULL CHECK (amount > 0),
    payment_method public.payment_method NOT NULL,
    note varchar(240),
    paid_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT uq_sale_payments_workspace_operation UNIQUE (workspace_id, operation_id),
    CONSTRAINT sale_payments_sale_workspace_fk
        FOREIGN KEY (sale_id, workspace_id)
        REFERENCES public.sales(id, workspace_id) ON DELETE CASCADE
);

CREATE INDEX ix_sale_payments_workspace_paid_at
    ON public.sale_payments(workspace_id, paid_at DESC, id);

ALTER TABLE public.sale_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sale_payments FORCE ROW LEVEL SECURITY;
REVOKE ALL ON public.sale_payments FROM anon, authenticated;
GRANT ALL ON public.sale_payments TO service_role;

COMMENT ON TABLE public.sale_payments IS
    'Immutable customer receipts, scoped to the workspace and parent sale; written through the CIME API.';

-- Preserve the paid amount already stored on older sales as the opening receipt.
INSERT INTO public.sale_payments
    (id, workspace_id, sale_id, user_id, created_by, operation_id,
     amount, payment_method, note, paid_at)
SELECT gen_random_uuid(), workspace_id, id, user_id,
       COALESCE(created_by, user_id), operation_id, amount_paid,
       payment_method, 'Règlement initial historique (reprise du solde)', occurred_at
FROM public.sales
WHERE amount_paid > 0;
