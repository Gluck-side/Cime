-- Add B-tree indexes for foreign-key lookups identified in the empty staging
-- database on 2026-11-08. Composite indexes also cover the matching single-
-- column foreign keys when that column is the leading key.
-- This migration is prepared locally; review and preview it before staging use.

CREATE INDEX IF NOT EXISTS ix_admin_audit_log_actor_id_fk
  ON public.admin_audit_log(actor_id);
CREATE INDEX IF NOT EXISTS ix_admin_audit_log_workspace_id_fk
  ON public.admin_audit_log(workspace_id);
CREATE INDEX IF NOT EXISTS ix_expenses_created_by_fk
  ON public.expenses(created_by);
CREATE INDEX IF NOT EXISTS ix_payment_provider_settings_updated_by_fk
  ON public.payment_provider_settings(updated_by);
CREATE INDEX IF NOT EXISTS ix_platform_settings_updated_by_fk
  ON public.platform_settings(updated_by);
CREATE INDEX IF NOT EXISTS ix_products_created_by_fk
  ON public.products(created_by);

CREATE INDEX IF NOT EXISTS ix_purchase_items_created_by_fk
  ON public.purchase_items(created_by);
CREATE INDEX IF NOT EXISTS ix_purchase_items_purchase_id_workspace_id_fk
  ON public.purchase_items(purchase_id, workspace_id);
CREATE INDEX IF NOT EXISTS ix_purchase_items_product_id_workspace_id_fk
  ON public.purchase_items(product_id, workspace_id);
CREATE INDEX IF NOT EXISTS ix_purchases_created_by_fk
  ON public.purchases(created_by);

CREATE INDEX IF NOT EXISTS ix_sale_items_created_by_fk
  ON public.sale_items(created_by);
CREATE INDEX IF NOT EXISTS ix_sale_items_sale_id_workspace_id_fk
  ON public.sale_items(sale_id, workspace_id);
CREATE INDEX IF NOT EXISTS ix_sale_items_product_id_workspace_id_fk
  ON public.sale_items(product_id, workspace_id);
CREATE INDEX IF NOT EXISTS ix_sales_created_by_fk
  ON public.sales(created_by);

CREATE INDEX IF NOT EXISTS ix_stock_movements_created_by_fk
  ON public.stock_movements(created_by);
CREATE INDEX IF NOT EXISTS ix_stock_movements_product_id_workspace_id_fk
  ON public.stock_movements(product_id, workspace_id);

CREATE INDEX IF NOT EXISTS ix_subscription_payments_created_by_fk
  ON public.subscription_payments(created_by);
CREATE INDEX IF NOT EXISTS ix_subscription_payments_plan_code_fk
  ON public.subscription_payments(plan_code);
CREATE INDEX IF NOT EXISTS ix_subscription_payments_subscription_id_fk
  ON public.subscription_payments(subscription_id);
CREATE INDEX IF NOT EXISTS ix_subscription_payments_user_id_fk
  ON public.subscription_payments(user_id);
CREATE INDEX IF NOT EXISTS ix_subscription_payments_verified_by_fk
  ON public.subscription_payments(verified_by);

CREATE INDEX IF NOT EXISTS ix_subscriptions_created_by_fk
  ON public.subscriptions(created_by);
CREATE INDEX IF NOT EXISTS ix_subscriptions_plan_code_fk
  ON public.subscriptions(plan_code);
CREATE INDEX IF NOT EXISTS ix_subscriptions_user_id_fk
  ON public.subscriptions(user_id);
CREATE INDEX IF NOT EXISTS ix_sync_conflicts_created_by_fk
  ON public.sync_conflicts(created_by);

CREATE INDEX IF NOT EXISTS ix_workspace_invitations_accepted_by_fk
  ON public.workspace_invitations(accepted_by);
CREATE INDEX IF NOT EXISTS ix_workspace_invitations_invited_by_fk
  ON public.workspace_invitations(invited_by);
CREATE INDEX IF NOT EXISTS ix_workspace_invitations_workspace_id_fk
  ON public.workspace_invitations(workspace_id);
CREATE INDEX IF NOT EXISTS ix_workspace_members_invited_by_fk
  ON public.workspace_members(invited_by);
CREATE INDEX IF NOT EXISTS ix_workspaces_created_by_fk
  ON public.workspaces(created_by);
CREATE INDEX IF NOT EXISTS ix_workspaces_workspace_type_fk
  ON public.workspaces(workspace_type);
