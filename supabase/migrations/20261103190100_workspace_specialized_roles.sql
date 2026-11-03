-- Add the commercial roles requested by the GLUCK ONE workspace model while
-- retaining legacy cashier/member role values for existing memberships.
ALTER TABLE public.workspace_members
  DROP CONSTRAINT workspace_members_role_check;
ALTER TABLE public.workspace_members
  ADD CONSTRAINT workspace_members_role_check
  CHECK (role IN ('admin','manager','cashier','seller','stock_manager','member','viewer'));

ALTER TABLE public.workspace_role_permissions
  DROP CONSTRAINT workspace_role_permissions_role_check;
ALTER TABLE public.workspace_role_permissions
  ADD CONSTRAINT workspace_role_permissions_role_check
  CHECK (role IN ('admin','manager','cashier','seller','stock_manager','member','viewer'));

INSERT INTO public.workspace_role_permissions(role, permission_key, allowed) VALUES
  ('seller','workspace.read',true),('seller','sales.read',true),
  ('seller','sales.write',true),('seller','sales.catalog.read',true),('seller','stock.read',true),
  ('cashier','sales.catalog.read',true),
  ('stock_manager','workspace.read',true),('stock_manager','products.read',true),
  ('stock_manager','products.write',true),('stock_manager','purchases.read',true),
  ('stock_manager','purchases.write',true),('stock_manager','stock.read',true),
  ('stock_manager','stock.write',true)
ON CONFLICT (role, permission_key) DO NOTHING;
