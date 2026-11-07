-- GLUCK ONE multi-workspace foundation.
-- This migration is intentionally local and un-applied. It preserves user_id for compatibility,
-- backfills existing records into each profile's personal workspace, and adds workspace scope.

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated, service_role;

CREATE TABLE public.workspace_types (
  code text PRIMARY KEY,
  label text NOT NULL,
  enabled boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO public.workspace_types(code, label) VALUES
  ('personal', 'Personnel'), ('family', 'Famille'),
  ('business', 'Entreprise'), ('agriculture', 'Agriculture')
ON CONFLICT (code) DO NOTHING;

CREATE TABLE public.workspaces (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_type text NOT NULL REFERENCES public.workspace_types(code),
  name varchar(120) NOT NULL,
  owner_user_id uuid NOT NULL REFERENCES public.profiles(id),
  created_by uuid NOT NULL REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_user_id)
);
CREATE INDEX workspaces_owner_idx ON public.workspaces(owner_user_id);

CREATE TABLE public.workspace_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id uuid NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('admin','manager','cashier','member','viewer')),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('invited','active','suspended','removed')),
  invited_by uuid REFERENCES public.profiles(id),
  joined_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (workspace_id, user_id),
  UNIQUE (workspace_id, id)
);
CREATE INDEX workspace_members_user_idx ON public.workspace_members(user_id, status);

CREATE TABLE public.workspace_invitations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id uuid NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  invited_by uuid NOT NULL REFERENCES public.profiles(id),
  email text,
  phone_number varchar(32),
  role text NOT NULL CHECK (role IN ('admin','manager','cashier','member','viewer')),
  token_hash text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted','expired','revoked')),
  expires_at timestamptz NOT NULL,
  accepted_by uuid REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((email IS NOT NULL) <> (phone_number IS NOT NULL))
);
CREATE INDEX workspace_invitations_pending_idx ON public.workspace_invitations(workspace_id, expires_at)
  WHERE status = 'pending';

CREATE TABLE public.workspace_settings (
  workspace_id uuid PRIMARY KEY REFERENCES public.workspaces(id) ON DELETE CASCADE,
  currency_code char(3) NOT NULL DEFAULT 'XOF',
  timezone_name text NOT NULL DEFAULT 'Africa/Ouagadougou',
  locale_code text NOT NULL DEFAULT 'fr-BF',
  settings jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.workspace_role_permissions (
  role text NOT NULL CHECK (role IN ('admin','manager','cashier','member','viewer')),
  permission_key text NOT NULL,
  allowed boolean NOT NULL,
  PRIMARY KEY (role, permission_key)
);
-- No broad product/cost permission for cashiers: their sales workflow must use a backend projection.
INSERT INTO public.workspace_role_permissions(role, permission_key, allowed) VALUES
  ('admin','workspace.read',true),('admin','workspace.members.read',true),('admin','workspace.members.manage',true),('admin','workspace.settings.manage',true),
  ('admin','products.read',true),('admin','products.write',true),('admin','sales.read',true),('admin','sales.write',true),
  ('admin','purchases.read',true),('admin','purchases.write',true),('admin','stock.read',true),('admin','stock.write',true),
  ('admin','expenses.read',true),('admin','expenses.write',true),('admin','subscriptions.read',true),('admin','subscriptions.manage',true),
  ('manager','workspace.read',true),('manager','workspace.members.read',true),('manager','workspace.members.manage',true),('manager','workspace.settings.manage',true),
  ('manager','products.read',true),('manager','products.write',true),('manager','sales.read',true),('manager','sales.write',true),
  ('manager','purchases.read',true),('manager','purchases.write',true),('manager','stock.read',true),('manager','stock.write',true),
  ('manager','expenses.read',true),('manager','expenses.write',true),('manager','subscriptions.read',true),
  ('cashier','workspace.read',true),('cashier','sales.read',true),('cashier','sales.write',true),('cashier','stock.read',true),
  ('member','workspace.read',true),('member','products.read',true),('member','sales.read',true),('member','purchases.read',true),('member','stock.read',true),('member','expenses.read',true),
  ('viewer','workspace.read',true),('viewer','products.read',true),('viewer','sales.read',true),('viewer','purchases.read',true),('viewer','stock.read',true),('viewer','expenses.read',true);

-- Existing users receive a private personal workspace. Existing records remain in it.
INSERT INTO public.workspaces(workspace_type, name, owner_user_id, created_by)
SELECT 'personal', COALESCE(NULLIF(p.full_name, ''), 'Espace personnel'), p.id, p.id
FROM public.profiles p
WHERE NOT EXISTS (
  SELECT 1 FROM public.workspaces w WHERE w.owner_user_id = p.id AND w.workspace_type = 'personal'
);
INSERT INTO public.workspace_members(workspace_id, user_id, role, status, invited_by, joined_at)
SELECT w.id, w.owner_user_id, 'admin', 'active', w.owner_user_id, now()
FROM public.workspaces w
WHERE w.workspace_type = 'personal'
ON CONFLICT (workspace_id, user_id) DO NOTHING;
INSERT INTO public.workspace_settings(workspace_id)
SELECT w.id FROM public.workspaces w WHERE w.workspace_type = 'personal'
ON CONFLICT (workspace_id) DO NOTHING;

ALTER TABLE public.products ADD COLUMN workspace_id uuid;
ALTER TABLE public.products ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.sales ADD COLUMN workspace_id uuid;
ALTER TABLE public.sales ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.sale_items ADD COLUMN workspace_id uuid;
ALTER TABLE public.sale_items ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.purchases ADD COLUMN workspace_id uuid;
ALTER TABLE public.purchases ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.purchase_items ADD COLUMN workspace_id uuid;
ALTER TABLE public.purchase_items ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.stock_movements ADD COLUMN workspace_id uuid;
ALTER TABLE public.stock_movements ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.expenses ADD COLUMN workspace_id uuid;
ALTER TABLE public.expenses ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.subscriptions ADD COLUMN workspace_id uuid;
ALTER TABLE public.subscriptions ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.subscription_payments ADD COLUMN workspace_id uuid;
ALTER TABLE public.subscription_payments ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.sync_conflicts ADD COLUMN workspace_id uuid;
ALTER TABLE public.sync_conflicts ADD COLUMN created_by uuid REFERENCES public.profiles(id);
ALTER TABLE public.admin_audit_log ADD COLUMN workspace_id uuid;

-- Backfill account-owned rows using their existing owner; child records inherit their parent scope.
UPDATE public.products t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.sales t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.purchases t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.stock_movements t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.expenses t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.subscriptions t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.subscription_payments t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.sync_conflicts t SET workspace_id = w.id, created_by = t.user_id
FROM public.workspaces w WHERE w.owner_user_id = t.user_id AND w.workspace_type = 'personal';
UPDATE public.sale_items i SET workspace_id = s.workspace_id, created_by = s.user_id
FROM public.sales s WHERE s.id = i.sale_id;
UPDATE public.purchase_items i SET workspace_id = p.workspace_id, created_by = p.user_id
FROM public.purchases p WHERE p.id = i.purchase_id;

-- Abort if legacy child references cross account ownership before enforcing same-workspace links.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.sale_items i JOIN public.sales s ON s.id=i.sale_id JOIN public.products p ON p.id=i.product_id WHERE s.workspace_id IS DISTINCT FROM p.workspace_id) THEN
    RAISE EXCEPTION 'sale_items contains a sale/product pair from different workspaces';
  END IF;
  IF EXISTS (SELECT 1 FROM public.purchase_items i JOIN public.purchases b ON b.id=i.purchase_id JOIN public.products p ON p.id=i.product_id WHERE b.workspace_id IS DISTINCT FROM p.workspace_id) THEN
    RAISE EXCEPTION 'purchase_items contains a purchase/product pair from different workspaces';
  END IF;
END
$$;

ALTER TABLE public.products ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.sales ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.sale_items ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.purchases ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.purchase_items ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.stock_movements ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.expenses ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.subscriptions ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.subscription_payments ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;
ALTER TABLE public.sync_conflicts ALTER COLUMN workspace_id SET NOT NULL, ALTER COLUMN created_by SET NOT NULL;

ALTER TABLE public.products ADD CONSTRAINT products_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.sales ADD CONSTRAINT sales_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.purchases ADD CONSTRAINT purchases_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.stock_movements ADD CONSTRAINT stock_movements_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.expenses ADD CONSTRAINT expenses_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.subscriptions ADD CONSTRAINT subscriptions_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.subscription_payments ADD CONSTRAINT subscription_payments_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.sync_conflicts ADD CONSTRAINT sync_conflicts_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);
ALTER TABLE public.admin_audit_log ADD CONSTRAINT admin_audit_workspace_fk FOREIGN KEY(workspace_id) REFERENCES public.workspaces(id);

ALTER TABLE public.products ADD CONSTRAINT products_id_workspace_unique UNIQUE(id, workspace_id);
ALTER TABLE public.sales ADD CONSTRAINT sales_id_workspace_unique UNIQUE(id, workspace_id);
ALTER TABLE public.purchases ADD CONSTRAINT purchases_id_workspace_unique UNIQUE(id, workspace_id);
ALTER TABLE public.sale_items ADD CONSTRAINT sale_items_parent_workspace_fk FOREIGN KEY(sale_id, workspace_id) REFERENCES public.sales(id, workspace_id);
ALTER TABLE public.sale_items ADD CONSTRAINT sale_items_product_workspace_fk FOREIGN KEY(product_id, workspace_id) REFERENCES public.products(id, workspace_id);
ALTER TABLE public.purchase_items ADD CONSTRAINT purchase_items_parent_workspace_fk FOREIGN KEY(purchase_id, workspace_id) REFERENCES public.purchases(id, workspace_id);
ALTER TABLE public.purchase_items ADD CONSTRAINT purchase_items_product_workspace_fk FOREIGN KEY(product_id, workspace_id) REFERENCES public.products(id, workspace_id);
ALTER TABLE public.stock_movements ADD CONSTRAINT stock_movements_product_workspace_fk FOREIGN KEY(product_id, workspace_id) REFERENCES public.products(id, workspace_id);
CREATE UNIQUE INDEX products_workspace_sku_unique ON public.products(workspace_id, sku) WHERE sku IS NOT NULL;
CREATE INDEX products_workspace_idx ON public.products(workspace_id);
CREATE INDEX sales_workspace_occurred_idx ON public.sales(workspace_id, occurred_at DESC);
CREATE INDEX purchases_workspace_occurred_idx ON public.purchases(workspace_id, occurred_at DESC);
CREATE INDEX stock_movements_workspace_created_idx ON public.stock_movements(workspace_id, created_at DESC);
CREATE INDEX expenses_workspace_occurred_idx ON public.expenses(workspace_id, occurred_at DESC);
CREATE INDEX subscriptions_workspace_idx ON public.subscriptions(workspace_id, status, expires_at DESC);
CREATE INDEX subscription_payments_workspace_idx ON public.subscription_payments(workspace_id, created_at DESC);
CREATE INDEX sync_conflicts_workspace_idx ON public.sync_conflicts(workspace_id, status);

-- New profiles get a personal workspace through the existing backend profile creation flow.
CREATE OR REPLACE FUNCTION private.create_personal_workspace_for_profile()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE workspace_id uuid;
BEGIN
  INSERT INTO public.workspaces(workspace_type, name, owner_user_id, created_by)
  VALUES ('personal', COALESCE(NULLIF(NEW.full_name, ''), 'Espace personnel'), NEW.id, NEW.id)
  RETURNING id INTO workspace_id;
  INSERT INTO public.workspace_members(workspace_id, user_id, role, status, invited_by, joined_at)
  VALUES (workspace_id, NEW.id, 'admin', 'active', NEW.id, pg_catalog.now());
  INSERT INTO public.workspace_settings(workspace_id) VALUES (workspace_id);
  RETURN NEW;
END
$$;
REVOKE ALL ON FUNCTION private.create_personal_workspace_for_profile() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER profiles_create_personal_workspace AFTER INSERT ON public.profiles
FOR EACH ROW EXECUTE FUNCTION private.create_personal_workspace_for_profile();

-- Compatibility for the current backend: old single-user writes without workspace_id map only to
-- that user's personal workspace. Shared workspace writes require explicit workspace_id and a later
-- backend authorization check. Child records always inherit the selected parent workspace.
CREATE OR REPLACE FUNCTION private.fill_legacy_workspace_fields()
RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE parent_workspace uuid; parent_creator uuid;
BEGIN
  IF TG_TABLE_NAME = 'sale_items' THEN
    SELECT s.workspace_id, s.user_id INTO parent_workspace, parent_creator FROM public.sales s WHERE s.id = NEW.sale_id;
    IF parent_workspace IS NULL THEN RAISE EXCEPTION 'Sale not found for workspace assignment'; END IF;
    NEW.workspace_id := parent_workspace;
    NEW.created_by := parent_creator;
  ELSIF TG_TABLE_NAME = 'purchase_items' THEN
    SELECT p.workspace_id, p.user_id INTO parent_workspace, parent_creator FROM public.purchases p WHERE p.id = NEW.purchase_id;
    IF parent_workspace IS NULL THEN RAISE EXCEPTION 'Purchase not found for workspace assignment'; END IF;
    NEW.workspace_id := parent_workspace;
    NEW.created_by := parent_creator;
  ELSE
    IF NEW.workspace_id IS NULL THEN
      SELECT w.id INTO NEW.workspace_id FROM public.workspaces w
      WHERE w.owner_user_id = NEW.user_id AND w.workspace_type = 'personal';
    END IF;
    IF NEW.created_by IS NULL THEN NEW.created_by := NEW.user_id; END IF;
    IF NEW.workspace_id IS NULL THEN RAISE EXCEPTION 'Personal workspace missing for user'; END IF;
  END IF;
  RETURN NEW;
END
$$;
DO $$
DECLARE table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY['products','sales','sale_items','purchases','purchase_items','stock_movements','expenses','subscriptions','subscription_payments','sync_conflicts'] LOOP
    EXECUTE format('CREATE TRIGGER %I BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION private.fill_legacy_workspace_fields()', table_name || '_fill_workspace', table_name);
  END LOOP;
END
$$;

CREATE OR REPLACE FUNCTION private.has_workspace_permission(target_workspace uuid, required_permission text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.workspaces w
    WHERE w.id = target_workspace AND w.owner_user_id = auth.uid()
  ) OR EXISTS (
    SELECT 1 FROM public.workspace_members m
    JOIN public.workspace_role_permissions rp ON rp.role = m.role AND rp.allowed
    WHERE m.workspace_id = target_workspace AND m.user_id = auth.uid() AND m.status = 'active'
      AND rp.permission_key = required_permission
  )
$$;
REVOKE ALL ON FUNCTION private.has_workspace_permission(uuid, text) FROM PUBLIC, anon, service_role;
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT EXECUTE ON FUNCTION private.has_workspace_permission(uuid, text) TO authenticated;

ALTER TABLE public.workspace_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_role_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_types FORCE ROW LEVEL SECURITY;
ALTER TABLE public.workspaces FORCE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_members FORCE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_invitations FORCE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_settings FORCE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_role_permissions FORCE ROW LEVEL SECURITY;
DO $$
DECLARE table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY['products','sales','sale_items','purchases','purchase_items','stock_movements','expenses','subscriptions','subscription_payments','sync_conflicts'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', table_name);
    EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY', table_name);
  END LOOP;
END
$$;
CREATE POLICY workspace_read_member ON public.workspaces FOR SELECT TO authenticated USING (private.has_workspace_permission(id, 'workspace.read'));
CREATE POLICY workspace_types_read ON public.workspace_types FOR SELECT TO authenticated USING (enabled);
CREATE POLICY workspace_member_read ON public.workspace_members FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR private.has_workspace_permission(workspace_id, 'workspace.members.read'));
CREATE POLICY workspace_invitation_manage ON public.workspace_invitations FOR ALL TO authenticated
  USING (private.has_workspace_permission(workspace_id, 'workspace.members.manage'))
  WITH CHECK (private.has_workspace_permission(workspace_id, 'workspace.members.manage'));
CREATE POLICY workspace_settings_read ON public.workspace_settings FOR SELECT TO authenticated
  USING (private.has_workspace_permission(workspace_id, 'workspace.read'));
CREATE POLICY workspace_settings_manage ON public.workspace_settings FOR UPDATE TO authenticated
  USING (private.has_workspace_permission(workspace_id, 'workspace.settings.manage'))
  WITH CHECK (private.has_workspace_permission(workspace_id, 'workspace.settings.manage'));
CREATE POLICY workspace_permissions_read ON public.workspace_role_permissions FOR SELECT TO authenticated USING (true);

-- Disable the baseline per-user policies; they would bypass workspace-role checks if table
-- grants are introduced later. Keep them deny-all so workspace-scoped policies below become the
-- only business-data path without dropping policy objects during deployment.
ALTER POLICY products_read_self ON public.products USING (false);
ALTER POLICY sales_read_self ON public.sales USING (false);
ALTER POLICY sale_items_read_self ON public.sale_items USING (false);
ALTER POLICY purchases_read_self ON public.purchases USING (false);
ALTER POLICY purchase_items_read_self ON public.purchase_items USING (false);
ALTER POLICY stock_read_self ON public.stock_movements USING (false);
ALTER POLICY expenses_read_self ON public.expenses USING (false);
ALTER POLICY subscriptions_read_self ON public.subscriptions USING (false);
ALTER POLICY sub_payments_read_self ON public.subscription_payments USING (false);
ALTER POLICY sync_conflicts_read_self ON public.sync_conflicts USING (false);

-- Apply table/operation RLS checks. Direct Data API privileges stay revoked: current Flutter uses
-- the Python backend, which must enforce workspace membership and field-level permissions itself.
DO $$
DECLARE item record;
BEGIN
  FOR item IN SELECT * FROM (VALUES
    ('products','products'),('sales','sales'),('sale_items','sales'),('purchases','purchases'),
    ('purchase_items','purchases'),('stock_movements','stock'),('expenses','expenses'),
    ('subscriptions','subscriptions'),('subscription_payments','subscriptions'),('sync_conflicts','workspace')
  ) AS scoped(table_name, permission_prefix)
  LOOP
    EXECUTE format('CREATE POLICY %I ON public.%I FOR SELECT TO authenticated USING (private.has_workspace_permission(workspace_id, %L))',
      item.table_name || '_workspace_select', item.table_name, item.permission_prefix || '.read');
    EXECUTE format('CREATE POLICY %I ON public.%I FOR INSERT TO authenticated WITH CHECK (private.has_workspace_permission(workspace_id, %L))',
      item.table_name || '_workspace_insert', item.table_name, item.permission_prefix || '.write');
    EXECUTE format('CREATE POLICY %I ON public.%I FOR UPDATE TO authenticated USING (private.has_workspace_permission(workspace_id, %L)) WITH CHECK (private.has_workspace_permission(workspace_id, %L))',
      item.table_name || '_workspace_update', item.table_name, item.permission_prefix || '.write', item.permission_prefix || '.write');
    EXECUTE format('CREATE POLICY %I ON public.%I FOR DELETE TO authenticated USING (private.has_workspace_permission(workspace_id, %L))',
      item.table_name || '_workspace_delete', item.table_name, item.permission_prefix || '.write');
  END LOOP;
END
$$;

-- Restrict client access to data-bearing tables until API routes implement workspace/field checks.
REVOKE ALL ON public.workspace_types, public.workspaces, public.workspace_members,
  public.workspace_invitations, public.workspace_settings, public.workspace_role_permissions,
  public.products, public.sales, public.sale_items, public.purchases, public.purchase_items,
  public.stock_movements, public.expenses, public.subscriptions, public.subscription_payments,
  public.sync_conflicts, public.admin_audit_log FROM anon, authenticated;
