"""Public, non-sensitive contact details for CIME assistance."""

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import PlatformSetting
from app.schemas import SupportContactRead

router = APIRouter(prefix="/api/v1/support", tags=["assistance"])


@router.get("/contact", response_model=SupportContactRead)
def support_contact(db: Session = Depends(get_db)) -> SupportContactRead:
    """Expose only explicitly configured public support contacts, never secrets."""
    number_setting = db.get(PlatformSetting, "support_whatsapp_number")
    email_setting = db.get(PlatformSetting, "support_email")
    number = number_setting.value if number_setting and number_setting.value else None
    email = email_setting.value if email_setting and email_setting.value else None
    return SupportContactRead(configured=number is not None or email is not None,
        whatsapp_number=number, email=email)
