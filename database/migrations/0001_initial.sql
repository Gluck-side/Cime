-- Apply to Supabase PostgreSQL with a migration role that can create policies/types.
CREATE TYPE profile_role AS ENUM ('merchant', 'support', 'admin', 'super_admin');
CREATE TYPE payment_method AS ENUM ('cash', 'orange_money', 'moov_money', 'telecel_money', 'other');
CREATE TYPE subscription_status AS ENUM ('active', 'suspended', 'expired');
CREATE TYPE payment_status AS ENUM ('pending', 'verified', 'rejected');

CREATE TABLE profiles (
  id uuid PRIMARY KEY,
  phone_number varchar(16) UNIQUE,
  full_name varchar(120),
  role profile_role NOT NULL DEFAULT 'merchant',
  must_change_pin boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  name varchar(120) NOT NULL, sku varchar(60), category varchar(80), unit varchar(32) NOT NULL DEFAULT 'unité',
  purchase_price integer NOT NULL DEFAULT 0 CHECK (purchase_price >= 0),
  average_cost integer NOT NULL DEFAULT 0 CHECK (average_cost >= 0),
  retail_price integer NOT NULL CHECK (retail_price >= 0),
  wholesale_price integer CHECK (wholesale_price >= 0),
  stock_quantity numeric(14,3) NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
  alert_threshold numeric(14,3) NOT NULL DEFAULT 0 CHECK (alert_threshold >= 0),
  archived boolean NOT NULL DEFAULT false, created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(), UNIQUE(user_id, sku)
);
CREATE TABLE sales (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  operation_id uuid NOT NULL, occurred_at timestamptz NOT NULL DEFAULT now(), customer_name varchar(120),
  due_date timestamptz, total_amount integer NOT NULL CHECK(total_amount >= 0),
  amount_paid integer NOT NULL CHECK(amount_paid >= 0 AND amount_paid <= total_amount),
  payment_method payment_method NOT NULL, UNIQUE(user_id, operation_id)
);
CREATE TABLE sale_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), sale_id uuid NOT NULL REFERENCES sales(id),
  product_id uuid NOT NULL REFERENCES products(id), product_name varchar(120) NOT NULL,
  quantity numeric(14,3) NOT NULL CHECK(quantity > 0), unit_price integer NOT NULL CHECK(unit_price >= 0),
  unit_cost integer NOT NULL CHECK(unit_cost >= 0)
);
CREATE TABLE purchases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  operation_id uuid NOT NULL, supplier_name varchar(120), occurred_at timestamptz NOT NULL DEFAULT now(),
  total_amount integer NOT NULL CHECK(total_amount >= 0),
  amount_paid integer NOT NULL CHECK(amount_paid >= 0 AND amount_paid <= total_amount), UNIQUE(user_id, operation_id)
);
CREATE TABLE purchase_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), purchase_id uuid NOT NULL REFERENCES purchases(id),
  product_id uuid NOT NULL REFERENCES products(id), product_name varchar(120) NOT NULL,
  quantity numeric(14,3) NOT NULL CHECK(quantity > 0), unit_cost integer NOT NULL CHECK(unit_cost >= 0)
);
CREATE TABLE stock_movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  product_id uuid NOT NULL REFERENCES products(id), operation_id uuid NOT NULL, kind varchar(24) NOT NULL,
  quantity_delta numeric(14,3) NOT NULL CHECK(quantity_delta <> 0), unit_cost integer NOT NULL DEFAULT 0,
  note varchar(240), created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(user_id, operation_id)
);
CREATE TABLE expenses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  operation_id uuid NOT NULL, label varchar(120) NOT NULL, category varchar(60) NOT NULL DEFAULT 'autre',
  amount integer NOT NULL CHECK(amount > 0), occurred_at timestamptz NOT NULL DEFAULT now(), note text,
  UNIQUE(user_id, operation_id)
);
CREATE TABLE subscription_plans (
  code varchar(24) PRIMARY KEY, label varchar(60) NOT NULL, monthly_price integer NOT NULL CHECK(monthly_price >= 0),
  max_products integer NOT NULL, max_operations_month integer NOT NULL, max_open_credits integer NOT NULL,
  history_days integer NOT NULL, voice_minutes integer NOT NULL, features json NOT NULL DEFAULT '{}',
  active boolean NOT NULL DEFAULT true, updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  plan_code varchar(24) NOT NULL REFERENCES subscription_plans(code), status subscription_status NOT NULL DEFAULT 'active',
  started_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, grace_days integer NOT NULL DEFAULT 7,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE subscription_payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  subscription_id uuid REFERENCES subscriptions(id), amount integer NOT NULL CHECK(amount >= 0),
  payment_method varchar(32) NOT NULL, reference varchar(120) UNIQUE NOT NULL,
  plan_code varchar(24) REFERENCES subscription_plans(code), months integer NOT NULL DEFAULT 1,
  provider_payment_id varchar(120) UNIQUE, checkout_url text,
  status payment_status NOT NULL DEFAULT 'pending', verified_by uuid REFERENCES profiles(id),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE admin_audit_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), actor_id uuid REFERENCES profiles(id),
  action varchar(80) NOT NULL, target_id varchar(80) NOT NULL, justification varchar(500) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE sync_conflicts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES profiles(id),
  operation_id uuid NOT NULL, entity_type varchar(32) NOT NULL, reason varchar(500) NOT NULL,
  client_updated_at timestamptz, server_updated_at timestamptz,
  status varchar(24) NOT NULL DEFAULT 'needs_review', created_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO subscription_plans VALUES
('discovery','Découverte',0,5,15,5,3,10,'{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true}',true,now()),
('basic','Basique',3000,25,150,15,3650,60,'{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true}',true,now()),
('standard','Standard',7500,60,500,25,3650,160,'{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true,"alerts":true,"full_debts":true,"detailed_pdf":true,"csv_export":true,"analytics":true}',true,now()),
('complete','Complet',15000,150,1500,50,3650,300,'{"offline":true,"daily_summary":true,"weekly_chart":true,"voice_input":true,"rankings":true,"basic_pdf":true,"image_export":true,"alerts":true,"full_debts":true,"detailed_pdf":true,"csv_export":true,"analytics":true,"assistant_advanced":true,"forecasts":true,"anomalies":true}',true,now());

-- The API uses a privileged PostgreSQL connection and MUST still filter each query by user_id.
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles FORCE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE products FORCE ROW LEVEL SECURITY;
ALTER TABLE sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE sales FORCE ROW LEVEL SECURITY;
ALTER TABLE sale_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE sale_items FORCE ROW LEVEL SECURITY;
ALTER TABLE purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchases FORCE ROW LEVEL SECURITY;
ALTER TABLE purchase_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_items FORCE ROW LEVEL SECURITY;
ALTER TABLE stock_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_movements FORCE ROW LEVEL SECURITY;
ALTER TABLE expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE expenses FORCE ROW LEVEL SECURITY;
ALTER TABLE subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscription_plans FORCE ROW LEVEL SECURITY;
ALTER TABLE subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscriptions FORCE ROW LEVEL SECURITY;
ALTER TABLE subscription_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscription_payments FORCE ROW LEVEL SECURITY;
ALTER TABLE admin_audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE admin_audit_log FORCE ROW LEVEL SECURITY;
ALTER TABLE sync_conflicts ENABLE ROW LEVEL SECURITY;
ALTER TABLE sync_conflicts FORCE ROW LEVEL SECURITY;

REVOKE ALL ON profiles, products, sales, sale_items, purchases, purchase_items, stock_movements, expenses, subscription_plans, subscriptions, subscription_payments, admin_audit_log, sync_conflicts FROM anon, authenticated;
GRANT SELECT ON profiles, products, sales, sale_items, purchases, purchase_items, stock_movements, expenses, subscriptions, subscription_payments, sync_conflicts TO authenticated;
GRANT UPDATE (full_name) ON profiles TO authenticated;

CREATE POLICY profile_read_self ON profiles FOR SELECT TO authenticated USING (id = auth.uid());
CREATE POLICY profile_name_update_self ON profiles FOR UPDATE TO authenticated USING (id = auth.uid()) WITH CHECK (id = auth.uid());
CREATE POLICY products_read_self ON products FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY sales_read_self ON sales FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY purchases_read_self ON purchases FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY expenses_read_self ON expenses FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY stock_read_self ON stock_movements FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY sale_items_read_self ON sale_items FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM sales WHERE sales.id = sale_id AND sales.user_id = auth.uid()));
CREATE POLICY purchase_items_read_self ON purchase_items FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM purchases WHERE purchases.id = purchase_id AND purchases.user_id = auth.uid()));
CREATE POLICY subscriptions_read_self ON subscriptions FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY sub_payments_read_self ON subscription_payments FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY sync_conflicts_read_self ON sync_conflicts FOR SELECT TO authenticated USING (user_id = auth.uid());
