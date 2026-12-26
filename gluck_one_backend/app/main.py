from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import inspect, text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.config import settings
from app.db import get_db
from app.routers import router
from app.admin import router as admin_router
from app.assistant_routes import router as assistant_router
from app.sync_routes import router as sync_router
from app.payment_routes import router as payment_router
from app.workspace_routes import router as workspace_router
from app.support_routes import router as support_router
from app.domain_routes import router as domain_router
from app.marketplace_routes import router as marketplace_router
from app.twilio_routes import router as twilio_router
from app.notifications import router as notifications_router
from app.prospecting_routes import router as prospecting_router

app = FastAPI(title="CIME API", version="0.1.0")
app.add_middleware(CORSMiddleware, allow_origins=settings().cors_origins,
    allow_credentials=True, allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "X-Webhook-Hash", "X-Workspace-ID"])
app.include_router(router)
app.include_router(admin_router)
app.include_router(assistant_router)
app.include_router(sync_router)
app.include_router(payment_router)
app.include_router(workspace_router)
app.include_router(support_router)
app.include_router(domain_router)
app.include_router(marketplace_router)
app.include_router(twilio_router)
app.include_router(notifications_router)
app.include_router(prospecting_router)

REQUIRED_READINESS_TABLES = {
    "admin_audit_log",
    "admin_permission_grants",
    "expenses",
    "profiles",
    "revoked_auth_sessions",
    "products",
    "purchase_items",
    "purchases",
    "sale_items",
    "sale_payments",
    "operation_cancellations",
    "sales",
    "stock_movements",
    "subscription_payments",
    "workspaces",
    "subscriptions",
    "workspace_members",
    "sync_conflicts",
    "workspace_domain_records",
    "subscription_plans",
    "payment_provider_settings",
    "platform_settings",
    "workspace_invitations",
    "workspace_role_permissions",
    "workspace_settings",
    "workspace_types",
    "vigie_runtime_config",
    "vigie_usage_events",
    "marketplace_listings",
    "marketplace_conversations",
    "marketplace_messages",
    "marketplace_business_profiles",
    "stock_level_alerts",
    "stock_level_alert_reads",
    "supplier_orders",
    "supplier_order_items",
    "customer_orders",
    "customer_order_items",
    "customer_order_payments",
    "push_devices",
    "app_notifications",
    "prospecting_activities",
    "prospecting_leads",
}


@app.get("/health", tags=["santé"])
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/ready", tags=["santé"])
def readiness(db: Session = Depends(get_db)) -> dict[str, str]:
    """Check database connectivity and critical schema without exposing details."""
    try:
        db.execute(text("SELECT 1"))
        available_tables = set(inspect(db.get_bind()).get_table_names())
    except SQLAlchemyError as exc:
        raise HTTPException(status_code=503,
            detail={"status": "not_ready", "database": "unavailable"}) from exc
    if not REQUIRED_READINESS_TABLES.issubset(available_tables):
        raise HTTPException(status_code=503,
            detail={"status": "not_ready", "database": "schema_incomplete"})
    return {"status": "ready", "database": "reachable"}
