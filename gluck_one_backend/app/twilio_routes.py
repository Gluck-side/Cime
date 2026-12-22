import logging
import re
from fastapi import APIRouter, Depends, HTTPException, Request, Response
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.admin import AdminIntegrationsRead
from app.config import settings
from app.db import get_db
from app.models import AdminAuditLog
from app.twilio_whatsapp import INBOUND_REPLY, configured, recipient_allowed, send_sandbox_message, verified_form

router = APIRouter(prefix="/api/v1", tags=["Twilio WhatsApp Sandbox"])
logger = logging.getLogger("cime.twilio_whatsapp")


class WhatsAppSandboxTestRequest(BaseModel):
    recipient: str = Field(pattern=r"^\+[1-9][0-9]{7,14}$")


@router.post("/webhooks/twilio/whatsapp/inbound")
async def inbound_message(request: Request, db: Session = Depends(get_db)):
    cfg = settings()
    fields = await verified_form(request, cfg)
    message_sid = fields.get("MessageSid", "")
    sender = fields.get("From", "")
    if not re.fullmatch(r"SM[0-9a-fA-F]{32}", message_sid):
        raise HTTPException(400, "Identifiant de message Twilio invalide.")
    if _inbound_event_seen(db, message_sid):
        return Response(content="<Response></Response>", media_type="application/xml")
    # Sandbox callbacks can contain PII and message text. Only record a validated
    # event ID and whether the sender was on the staging allowlist.
    if not sender.startswith("whatsapp:+"):
        raise HTTPException(400, "Expéditeur WhatsApp invalide.")
    sender_number = sender.removeprefix("whatsapp:")
    allowed = recipient_allowed(cfg, sender_number)
    logger.info("twilio_whatsapp_inbound sid=%s allowed_sender=%s", message_sid, allowed)
    _record_event(db, "inbound_received", message_sid, {"allowed_sender": allowed},
                  "Message entrant Sandbox signé; contenu et numéro exclus du journal.")
    if not allowed:
        return Response(content="<Response></Response>", media_type="application/xml")
    escaped_reply = (INBOUND_REPLY.replace("&", "&amp;").replace("<", "&lt;")
                     .replace(">", "&gt;").replace('"', "&quot;").replace("'", "&apos;"))
    twiml = f"<?xml version=\"1.0\" encoding=\"UTF-8\"?><Response><Message>{escaped_reply}</Message></Response>"
    return Response(content=twiml, media_type="application/xml")


@router.post("/webhooks/twilio/whatsapp/status", status_code=204)
async def message_status(request: Request, db: Session = Depends(get_db)):
    fields = await verified_form(request, settings())
    sid = fields.get("MessageSid", "")
    state = fields.get("MessageStatus", "")
    if not re.fullmatch(r"SM[0-9a-fA-F]{32}", sid):
        raise HTTPException(400, "Identifiant de message Twilio invalide.")
    allowed_states = {"accepted", "scheduled", "queued", "sending", "sent",
                      "failed", "delivered", "undelivered", "receiving",
                      "received", "read", "canceled"}
    if state not in allowed_states:
        raise HTTPException(400, "État de message Twilio inconnu.")
    if _status_event_seen(db, sid, state):
        return Response(status_code=204)
    error_code = fields.get("ErrorCode", "")
    if error_code and not re.fullmatch(r"[0-9]{1,8}", error_code):
        error_code = "invalid"
    logger.info("twilio_whatsapp_status sid=%s status=%s error_code=%s",
                sid, state, error_code or "none")
    _record_event(db, "delivery_status", sid,
                  {"status": state, "error_code": error_code or None},
                  "Rappel d’état Twilio signé; numéro et contenu exclus du journal.")
    return Response(status_code=204)


@router.post("/admin/integrations/twilio-whatsapp/test-message")
async def send_test_message(payload: WhatsAppSandboxTestRequest,
                            admin: AdminIntegrationsRead,
                            db: Session = Depends(get_db)):
    cfg = settings()
    if cfg.app_env.lower() != "staging":
        raise HTTPException(403, "Les messages Twilio sont réservés au STAGING.")
    result = await send_sandbox_message(cfg, payload.recipient)
    logger.info("twilio_whatsapp_test_message sid=%s status=%s", result["message_sid"], result["status"])
    _record_event(db, "test_message_submitted", result["message_sid"],
                  {"status": result["status"]},
                  "Message fixe soumis au Sandbox par un administrateur; destinataire et texte exclus du journal.")
    return {"environment": "staging", **result,
            "message": "Message de test soumis au WhatsApp Sandbox. La livraison doit être confirmée par le rappel Twilio."}


def _record_event(db: Session, event_type: str, sid: str, value: dict, justification: str) -> None:
    # Reuse the existing admin integration ledger. Twilio's body and phone fields
    # are intentionally excluded. The message SID is retained for status correlation.
    try:
        db.add(AdminAuditLog(actor_id=None, action="integration.check",
            target_id="twilio_whatsapp", justification=justification,
            old_value=None, new_value={"status": value.get("status", event_type),
                "message": event_type, "message_sid": sid, **value}))
        db.commit()
    except SQLAlchemyError:
        db.rollback()
        logger.warning("twilio_whatsapp_audit_write_failed event=%s", event_type)


def _inbound_event_seen(db: Session, sid: str) -> bool:
    try:
        existing = db.scalar(select(AdminAuditLog.id).where(
            AdminAuditLog.action == "integration.check",
            AdminAuditLog.target_id == "twilio_whatsapp",
            AdminAuditLog.new_value["message_sid"].as_string() == sid,
            AdminAuditLog.new_value["message"].as_string() == "inbound_received").limit(1))
        return existing is not None
    except SQLAlchemyError:
        db.rollback()
        logger.warning("twilio_whatsapp_idempotency_lookup_failed")
        return False


def _status_event_seen(db: Session, sid: str, state: str) -> bool:
    """Ignore a retried delivery callback already recorded for this message state."""
    try:
        existing = db.scalar(select(AdminAuditLog.id).where(
            AdminAuditLog.action == "integration.check",
            AdminAuditLog.target_id == "twilio_whatsapp",
            AdminAuditLog.new_value["message_sid"].as_string() == sid,
            AdminAuditLog.new_value["message"].as_string() == "delivery_status",
            AdminAuditLog.new_value["status"].as_string() == state).limit(1))
        return existing is not None
    except SQLAlchemyError:
        db.rollback()
        logger.warning("twilio_whatsapp_status_idempotency_lookup_failed")
        return False
