-- Enforce idempotency across all active members of one workspace.
-- This is additive and preserves the existing per-user constraints.
CREATE UNIQUE INDEX IF NOT EXISTS uq_workspaces_personal_owner
  ON public.workspaces(owner_user_id) WHERE workspace_type = 'personal';
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.sales
    GROUP BY workspace_id, operation_id HAVING count(*) > 1
  ) THEN RAISE EXCEPTION 'Duplicate sales operation_id values exist within a workspace'; END IF;
  IF EXISTS (
    SELECT 1 FROM public.purchases
    GROUP BY workspace_id, operation_id HAVING count(*) > 1
  ) THEN RAISE EXCEPTION 'Duplicate purchase operation_id values exist within a workspace'; END IF;
  IF EXISTS (
    SELECT 1 FROM public.expenses
    GROUP BY workspace_id, operation_id HAVING count(*) > 1
  ) THEN RAISE EXCEPTION 'Duplicate expense operation_id values exist within a workspace'; END IF;
  IF EXISTS (
    SELECT 1 FROM public.stock_movements
    GROUP BY workspace_id, operation_id HAVING count(*) > 1
  ) THEN RAISE EXCEPTION 'Duplicate stock operation_id values exist within a workspace'; END IF;
END;
$$;

CREATE UNIQUE INDEX uq_sales_workspace_operation
  ON public.sales(workspace_id, operation_id);
CREATE UNIQUE INDEX uq_purchases_workspace_operation
  ON public.purchases(workspace_id, operation_id);
CREATE UNIQUE INDEX uq_expenses_workspace_operation
  ON public.expenses(workspace_id, operation_id);
CREATE UNIQUE INDEX uq_stock_movements_workspace_operation
  ON public.stock_movements(workspace_id, operation_id);
