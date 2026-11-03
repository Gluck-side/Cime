"""Add workspace ownership and server authorization tables."""
from alembic import op
import sqlalchemy as sa


revision = "20261103_workspaces"
down_revision = "20261103_sub_catalog"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table("workspace_types",
        sa.Column("code", sa.String(24), primary_key=True),
        sa.Column("label", sa.String(80), nullable=False),
        sa.Column("enabled", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()))
    op.execute("""INSERT INTO workspace_types(code,label) VALUES
        ('personal','Personnel'),('family','Famille'),('business','Entreprise'),
        ('agriculture','Agriculture') ON CONFLICT (code) DO NOTHING""")
    op.create_table("workspaces",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("workspace_type", sa.String(24), sa.ForeignKey("workspace_types.code"), nullable=False),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("owner_user_id", sa.Uuid(), sa.ForeignKey("profiles.id"), nullable=False),
        sa.Column("created_by", sa.Uuid(), sa.ForeignKey("profiles.id"), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.UniqueConstraint("id", "owner_user_id", name="uq_workspaces_id_owner"))
    op.create_index("ix_workspaces_owner_user_id", "workspaces", ["owner_user_id"])
    op.create_index("uq_workspaces_personal_owner", "workspaces", ["owner_user_id"], unique=True,
        postgresql_where=sa.text("workspace_type = 'personal'"))
    op.create_table("workspace_members",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("workspace_id", sa.Uuid(), sa.ForeignKey("workspaces.id", ondelete="CASCADE"), nullable=False),
        sa.Column("user_id", sa.Uuid(), sa.ForeignKey("profiles.id", ondelete="CASCADE"), nullable=False),
        sa.Column("role", sa.String(24), nullable=False),
        sa.Column("status", sa.String(16), nullable=False, server_default="active"),
        sa.Column("invited_by", sa.Uuid(), sa.ForeignKey("profiles.id")),
        sa.Column("joined_at", sa.DateTime(timezone=True)),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.UniqueConstraint("workspace_id", "user_id", name="uq_workspace_member"),
        sa.CheckConstraint("role IN ('admin','manager','cashier','seller','stock_manager','member','viewer')", name="workspace_members_role_check"),
        sa.CheckConstraint("status IN ('invited','active','suspended','removed')", name="workspace_members_status_check"))
    op.create_index("ix_workspace_members_workspace_id", "workspace_members", ["workspace_id"])
    op.create_index("ix_workspace_members_user_id", "workspace_members", ["user_id", "status"])
    op.create_table("workspace_invitations",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("workspace_id", sa.Uuid(), sa.ForeignKey("workspaces.id", ondelete="CASCADE"), nullable=False),
        sa.Column("invited_by", sa.Uuid(), sa.ForeignKey("profiles.id"), nullable=False),
        sa.Column("email", sa.Text()), sa.Column("phone_number", sa.String(32)),
        sa.Column("role", sa.String(24), nullable=False),
        sa.Column("token_hash", sa.String(128), unique=True, nullable=False),
        sa.Column("status", sa.String(16), nullable=False, server_default="pending"),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("accepted_by", sa.Uuid(), sa.ForeignKey("profiles.id")),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("(email IS NOT NULL) <> (phone_number IS NOT NULL)", name="workspace_invitation_target_check"))
    op.create_index("ix_workspace_invitations_workspace_id", "workspace_invitations", ["workspace_id"])
    op.create_table("workspace_settings",
        sa.Column("workspace_id", sa.Uuid(), sa.ForeignKey("workspaces.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("currency_code", sa.String(3), nullable=False, server_default="XOF"),
        sa.Column("timezone_name", sa.String(80), nullable=False, server_default="Africa/Ouagadougou"),
        sa.Column("locale_code", sa.String(12), nullable=False, server_default="fr-BF"),
        sa.Column("settings", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()))
    op.create_table("workspace_role_permissions",
        sa.Column("role", sa.String(24), primary_key=True),
        sa.Column("permission_key", sa.String(80), primary_key=True),
        sa.Column("allowed", sa.Boolean(), nullable=False),
        sa.CheckConstraint("role IN ('admin','manager','cashier','seller','stock_manager','member','viewer')", name="workspace_role_permissions_role_check"))
    op.execute("""INSERT INTO workspace_role_permissions(role,permission_key,allowed) VALUES
      ('admin','workspace.read',true),('admin','workspace.members.read',true),('admin','workspace.members.manage',true),('admin','workspace.settings.manage',true),
      ('admin','products.read',true),('admin','products.write',true),('admin','sales.read',true),('admin','sales.write',true),('admin','purchases.read',true),('admin','purchases.write',true),('admin','stock.read',true),('admin','stock.write',true),('admin','expenses.read',true),('admin','expenses.write',true),('admin','subscriptions.read',true),('admin','subscriptions.manage',true),
      ('manager','workspace.read',true),('manager','workspace.members.read',true),('manager','workspace.members.manage',true),('manager','workspace.settings.manage',true),
      ('manager','products.read',true),('manager','products.write',true),('manager','sales.read',true),('manager','sales.write',true),('manager','purchases.read',true),('manager','purchases.write',true),('manager','stock.read',true),('manager','stock.write',true),('manager','expenses.read',true),('manager','expenses.write',true),('manager','subscriptions.read',true),
      ('cashier','workspace.read',true),('cashier','sales.read',true),('cashier','sales.write',true),('cashier','sales.catalog.read',true),('cashier','stock.read',true),
      ('member','workspace.read',true),('member','products.read',true),('member','sales.read',true),('member','purchases.read',true),('member','stock.read',true),('member','expenses.read',true),
      ('viewer','workspace.read',true),('viewer','products.read',true),('viewer','sales.read',true),('viewer','purchases.read',true),('viewer','stock.read',true),('viewer','expenses.read',true),
      ('seller','workspace.read',true),('seller','sales.read',true),('seller','sales.write',true),('seller','sales.catalog.read',true),('seller','stock.read',true),
      ('stock_manager','workspace.read',true),('stock_manager','products.read',true),('stock_manager','products.write',true),('stock_manager','purchases.read',true),('stock_manager','purchases.write',true),('stock_manager','stock.read',true),('stock_manager','stock.write',true)""")

    op.execute("""INSERT INTO workspaces(id,workspace_type,name,owner_user_id,created_by)
        SELECT gen_random_uuid(),'personal',COALESCE(NULLIF(full_name,''),'Espace personnel'),id,id FROM profiles""")
    op.execute("""INSERT INTO workspace_members(id,workspace_id,user_id,role,status,invited_by,joined_at)
        SELECT gen_random_uuid(),id,owner_user_id,'admin','active',owner_user_id,now() FROM workspaces WHERE workspace_type='personal'""")
    op.execute("""INSERT INTO workspace_settings(workspace_id)
        SELECT id FROM workspaces WHERE workspace_type='personal'""")

    tables = ("products", "sales", "sale_items", "purchases", "purchase_items", "stock_movements",
              "expenses", "subscriptions", "subscription_payments", "sync_conflicts")
    for table in tables:
        op.add_column(table, sa.Column("workspace_id", sa.Uuid()))
        op.add_column(table, sa.Column("created_by", sa.Uuid()))
    op.add_column("admin_audit_log", sa.Column("workspace_id", sa.Uuid()))
    for table in ("products", "sales", "purchases", "stock_movements", "expenses",
                  "subscriptions", "subscription_payments", "sync_conflicts"):
        op.execute(f"""UPDATE {table} t SET workspace_id=w.id, created_by=t.user_id
            FROM workspaces w WHERE w.owner_user_id=t.user_id AND w.workspace_type='personal'""")
    op.execute("""UPDATE sale_items t SET workspace_id=s.workspace_id,created_by=s.user_id
        FROM sales s WHERE s.id=t.sale_id""")
    op.execute("""UPDATE purchase_items t SET workspace_id=p.workspace_id,created_by=p.user_id
        FROM purchases p WHERE p.id=t.purchase_id""")
    op.execute("""DO $$ BEGIN
      IF EXISTS (SELECT 1 FROM sale_items i JOIN sales s ON s.id=i.sale_id JOIN products p ON p.id=i.product_id WHERE s.workspace_id IS DISTINCT FROM p.workspace_id)
        THEN RAISE EXCEPTION 'sale_items contains a sale/product pair from different workspaces'; END IF;
      IF EXISTS (SELECT 1 FROM purchase_items i JOIN purchases b ON b.id=i.purchase_id JOIN products p ON p.id=i.product_id WHERE b.workspace_id IS DISTINCT FROM p.workspace_id)
        THEN RAISE EXCEPTION 'purchase_items contains a purchase/product pair from different workspaces'; END IF;
    END $$""")
    for table in tables:
        op.alter_column(table, "workspace_id", nullable=False)
        op.alter_column(table, "created_by", nullable=False)
        op.create_foreign_key(f"{table}_workspace_fk", table, "workspaces", ["workspace_id"], ["id"])
        op.create_foreign_key(f"{table}_created_by_fk", table, "profiles", ["created_by"], ["id"])
        op.create_index(f"ix_{table}_workspace_id", table, ["workspace_id"])
    op.create_foreign_key("admin_audit_workspace_fk", "admin_audit_log", "workspaces", ["workspace_id"], ["id"])
    for table in ("products", "sales", "purchases"):
        op.create_unique_constraint(f"{table}_id_workspace_unique", table, ["id", "workspace_id"])
    op.create_foreign_key("sale_items_parent_workspace_fk", "sale_items", "sales",
        ["sale_id", "workspace_id"], ["id", "workspace_id"])
    op.create_foreign_key("sale_items_product_workspace_fk", "sale_items", "products",
        ["product_id", "workspace_id"], ["id", "workspace_id"])
    op.create_foreign_key("purchase_items_parent_workspace_fk", "purchase_items", "purchases",
        ["purchase_id", "workspace_id"], ["id", "workspace_id"])
    op.create_foreign_key("purchase_items_product_workspace_fk", "purchase_items", "products",
        ["product_id", "workspace_id"], ["id", "workspace_id"])
    op.create_foreign_key("stock_movements_product_workspace_fk", "stock_movements", "products",
        ["product_id", "workspace_id"], ["id", "workspace_id"])
    for table in ("sales", "purchases", "expenses", "stock_movements"):
        op.create_index(f"uq_{table}_workspace_operation", table,
            ["workspace_id", "operation_id"], unique=True)


def downgrade():
    raise RuntimeError("La migration workspace n’a pas de downgrade automatique sûr : sauvegarder et planifier une migration de retour manuelle.")
