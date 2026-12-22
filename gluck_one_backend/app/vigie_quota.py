"""Server-side quota reservation for external VIGIE requests.

Only provider, workspace, outcome, and timestamps are retained. Prompts,
responses, customer names, and token values never enter this ledger.
"""
from dataclasses import dataclass
from datetime import datetime, timezone
import uuid

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import SubscriptionPlan, VigieRuntimeConfig, VigieUsageEvent
from app.plans import state_for_workspace
from app.vigie_models import effective_vigie_model


@dataclass(frozen=True)
class VigieReservation:
    event_id: uuid.UUID | None
    provider: str
    model: str | None
    blocked_reason: str | None = None


def reserve_external_text(workspace_id: uuid.UUID, db: Session) -> VigieReservation:
    # The singleton lock serializes reservations, so concurrent requests cannot
    # both pass after the final slot has been consumed.
    config = db.scalar(select(VigieRuntimeConfig).where(
        VigieRuntimeConfig.id == 1).with_for_update())
    if config is None or not config.enabled or config.provider != "cloudflare_workers_ai":
        return VigieReservation(None, "local_rules", None,
                                "IA externe désactivée; règles locales utilisées.")

    state = state_for_workspace(workspace_id, db)
    # Quota settings are runtime cost controls, so read the current plan config
    # even for subscriptions whose commercial terms were snapshotted earlier.
    plan_row = db.get(SubscriptionPlan, state.plan.code)
    plan_quotas = (plan_row.vigie_quotas if plan_row is not None
                   else state.plan.vigie_quotas)
    plan_daily = int((plan_quotas or {}).get("ai_text_daily", 0))
    plan_monthly = int((plan_quotas or {}).get("ai_text_monthly", 0))
    global_daily = config.global_text_daily
    global_monthly = config.global_text_monthly
    if min(plan_daily, plan_monthly, global_daily, global_monthly) <= 0:
        return VigieReservation(None, "local_rules", None,
                                "Quota VIGIE non configuré; règles locales utilisées.")

    now = datetime.now(timezone.utc)
    day_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    month_start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    workspace_today = db.scalar(select(func.count()).select_from(VigieUsageEvent).where(
        VigieUsageEvent.workspace_id == workspace_id,
        VigieUsageEvent.created_at >= day_start)) or 0
    workspace_month = db.scalar(select(func.count()).select_from(VigieUsageEvent).where(
        VigieUsageEvent.workspace_id == workspace_id,
        VigieUsageEvent.created_at >= month_start)) or 0
    global_today = db.scalar(select(func.count()).select_from(VigieUsageEvent).where(
        VigieUsageEvent.created_at >= day_start)) or 0
    global_month = db.scalar(select(func.count()).select_from(VigieUsageEvent).where(
        VigieUsageEvent.created_at >= month_start)) or 0

    if workspace_today >= plan_daily or global_today >= global_daily:
        return VigieReservation(None, "local_rules", None,
                                "Quota quotidien VIGIE atteint; règles locales utilisées.")
    if workspace_month >= plan_monthly or global_month >= global_monthly:
        return VigieReservation(None, "local_rules", None,
                                "Quota mensuel VIGIE atteint; règles locales utilisées.")

    event = VigieUsageEvent(workspace_id=workspace_id, modality="text",
                            provider=config.provider, status="started")
    db.add(event)
    db.commit()
    return VigieReservation(event.id, config.provider,
                            effective_vigie_model(config.model))


def finish_external_text(event_id: uuid.UUID | None, *, succeeded: bool, db: Session) -> None:
    if event_id is None:
        return
    event = db.get(VigieUsageEvent, event_id)
    if event is not None:
        event.status = "succeeded" if succeeded else "failed"
        db.commit()
