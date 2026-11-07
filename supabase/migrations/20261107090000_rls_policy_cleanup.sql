-- Remove the deny-all legacy SELECT policies after workspace-scoped policies are in place.
-- Their USING (false) expressions do not grant access, but keep PostgreSQL's permissive-policy
-- planner warnings active alongside the workspace policies.
DROP POLICY IF EXISTS products_read_self ON public.products;
DROP POLICY IF EXISTS sales_read_self ON public.sales;
DROP POLICY IF EXISTS sale_items_read_self ON public.sale_items;
DROP POLICY IF EXISTS purchases_read_self ON public.purchases;
DROP POLICY IF EXISTS purchase_items_read_self ON public.purchase_items;
DROP POLICY IF EXISTS stock_read_self ON public.stock_movements;
DROP POLICY IF EXISTS expenses_read_self ON public.expenses;
DROP POLICY IF EXISTS subscriptions_read_self ON public.subscriptions;
DROP POLICY IF EXISTS sub_payments_read_self ON public.subscription_payments;
DROP POLICY IF EXISTS sync_conflicts_read_self ON public.sync_conflicts;

-- Keep the same per-user access semantics while allowing auth.uid() to be evaluated once
-- per statement rather than once for every candidate row.
ALTER POLICY profile_read_self ON public.profiles
  USING (id = (SELECT auth.uid()));
ALTER POLICY profile_name_update_self ON public.profiles
  USING (id = (SELECT auth.uid()))
  WITH CHECK (id = (SELECT auth.uid()));
ALTER POLICY workspace_member_read ON public.workspace_members
  USING (
    user_id = (SELECT auth.uid())
    OR private.has_workspace_permission(workspace_id, 'workspace.members.read')
  );

