-- Local migration proposal: server receipt timestamps for late offline sync.
-- Apply only after review and testing on an isolated PostgreSQL/Supabase project.
ALTER TABLE sales ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE purchases ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE expenses ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
CREATE INDEX ix_products_user_updated_id ON products (user_id, updated_at, id);
CREATE INDEX ix_sales_user_created_id ON sales (user_id, created_at, id);
CREATE INDEX ix_purchases_user_created_id ON purchases (user_id, created_at, id);
CREATE INDEX ix_expenses_user_created_id ON expenses (user_id, created_at, id);
CREATE INDEX ix_sync_conflicts_user_status_created_id ON sync_conflicts (user_id, status, created_at, id);
