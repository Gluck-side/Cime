-- Keep the legacy deny-all policy objects, but remove them from the authenticated role.
-- They cannot grant access; changing the target avoids redundant permissive policies while
-- preserving the no-DROP deployment approach used by the workspace migration.
ALTER POLICY products_read_self ON public.products TO postgres USING (false);
ALTER POLICY sales_read_self ON public.sales TO postgres USING (false);
ALTER POLICY sale_items_read_self ON public.sale_items TO postgres USING (false);
ALTER POLICY purchases_read_self ON public.purchases TO postgres USING (false);
ALTER POLICY purchase_items_read_self ON public.purchase_items TO postgres USING (false);
ALTER POLICY stock_read_self ON public.stock_movements TO postgres USING (false);
ALTER POLICY expenses_read_self ON public.expenses TO postgres USING (false);
ALTER POLICY subscriptions_read_self ON public.subscriptions TO postgres USING (false);
ALTER POLICY sub_payments_read_self ON public.subscription_payments TO postgres USING (false);
ALTER POLICY sync_conflicts_read_self ON public.sync_conflicts TO postgres USING (false);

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
