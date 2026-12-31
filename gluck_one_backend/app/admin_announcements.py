"""Super Admin publishing routes for the in-app CIME announcement inbox."""
import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, func, select
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, Session, mapped_column

from app.admin import SuperAdminProfile
from app.db import Base, get_db
from app.models import AdminAuditLog

router = APIRouter(prefix="/api/v1", tags=["notifications"])


class InAppAnnouncement(Base):
    __tablename__ = "in_app_announcements"
    __table_args__ = (
        CheckConstraint("kind IN ('info','update','maintenance')",
                        name="in_app_announcements_kind_check"),
        Index("ix_in_app_announcements_feed", "archived_at", "created_at"),
    )
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True,
                                          default=uuid.uuid4)
    title: Mapped[str] = mapped_column(String(120), nullable=False)
    body: Mapped[str] = mapped_column(Text, nullable=False)
    kind: Mapped[str] = mapped_column(String(16), nullable=False, default="info")
    created_by: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True),
        ForeignKey("profiles.id"), nullable=False)
    created_at: Mapped[datetime] = mapped_column(nullable=False,
        server_default=func.now())
    archived_at: Mapped[datetime | None] = mapped_column(nullable=True)


class InAppAnnouncementRead(Base):
    __tablename__ = "in_app_announcement_reads"
    user_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True),
        ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True)
    announcement_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True),
        ForeignKey("in_app_announcements.id", ondelete="CASCADE"), primary_key=True)
    read_at: Mapped[datetime] = mapped_column(nullable=False, server_default=func.now())


class AnnouncementCreate(BaseModel):
    title: str = Field(min_length=3, max_length=120)
    body: str = Field(min_length=1, max_length=4000)
    kind: str = Field(default="info", pattern="^(info|update|maintenance)$")


def _serialize(row: InAppAnnouncement) -> dict:
    return {
        "id": str(row.id), "title": row.title, "body": row.body,
        "kind": row.kind, "created_at": row.created_at.isoformat(),
        "archived_at": row.archived_at.isoformat() if row.archived_at else None,
        "is_read": False, "read_at": None,
    }


@router.get("/admin/announcements")
def list_admin_announcements(admin: SuperAdminProfile,
                             db: Session = Depends(get_db)):
    rows = db.scalars(select(InAppAnnouncement)
        .order_by(InAppAnnouncement.created_at.desc()).limit(200)).all()
    return {"items": [_serialize(row) for row in rows]}


@router.post("/admin/announcements", status_code=201)
def publish_announcement(payload: AnnouncementCreate,
                         admin: SuperAdminProfile,
                         db: Session = Depends(get_db)):
    title, body = payload.title.strip(), payload.body.strip()
    if len(title) < 3 or not body:
        raise HTTPException(422, "Le titre et le message sont obligatoires.")
    row = InAppAnnouncement(title=title, body=body, kind=payload.kind,
                            created_by=admin.id)
    db.add(row)
    db.flush()
    db.add(AdminAuditLog(actor_id=admin.id, action="announcement.published",
        target_id=str(row.id),
        justification="Publication d’une information dans la boîte de réception CIME.",
        new_value={"title": row.title, "kind": row.kind}))
    db.commit()
    db.refresh(row)
    return _serialize(row)


@router.post("/admin/announcements/{announcement_id}/archive")
def archive_announcement(announcement_id: uuid.UUID,
                         admin: SuperAdminProfile,
                         db: Session = Depends(get_db)):
    row = db.scalar(select(InAppAnnouncement)
        .where(InAppAnnouncement.id == announcement_id).with_for_update())
    if row is None:
        raise HTTPException(404, "Notification introuvable.")
    if row.archived_at is None:
        now = datetime.now(timezone.utc)
        row.archived_at = now
        db.add(AdminAuditLog(actor_id=admin.id, action="announcement.archived",
            target_id=str(row.id),
            justification="Retrait d’une information de la boîte de réception active.",
            old_value={"archived_at": None},
            new_value={"archived_at": now.isoformat()}))
        db.commit()
        db.refresh(row)
    return _serialize(row)
