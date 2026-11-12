from sqlalchemy import select
from pydantic import ValidationError
import pytest

from app.models import AdminAuditLog, PlatformSetting, Role
from app.schemas import LegalDocumentUpdate


def test_legal_documents_are_publicly_readable_but_only_super_admin_can_edit(client, database):
    initial = client.get("/api/v1/legal-documents/terms")
    assert initial.status_code == 200
    assert initial.json() == {
        "kind": "terms", "title": "Conditions d’utilisation",
        "content": None, "updated_at": None,
    }

    content = ("Conditions d’utilisation GLUCK ONE. " + ("Texte juridique détaillé. " * 8)).strip()
    payload = {"title": "Conditions d’utilisation", "content": content}
    denied = client.put("/api/v1/admin/legal-documents/terms", json=payload)
    assert denied.status_code == 403

    client.current_user.role = Role.super_admin
    db = database()
    stored_profile = db.get(type(client.current_user), client.current_user.id)
    stored_profile.role = Role.super_admin
    db.commit()
    db.close()

    saved = client.put("/api/v1/admin/legal-documents/terms", json=payload)
    assert saved.status_code == 200, saved.text
    result = saved.json()
    assert result["kind"] == "terms"
    assert result["title"] == payload["title"]
    assert result["content"] == content
    assert result["updated_at"] is not None
    assert client.get("/api/v1/legal-documents/terms").json()["content"] == content

    db = database()
    setting = db.get(PlatformSetting, "legal_terms_fr")
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "platform.legal_document.updated"))
    assert setting.value == content
    assert setting.updated_by == client.current_user.id
    assert audit.actor_id == client.current_user.id
    assert audit.old_value is None
    assert audit.new_value == payload
    db.close()


def test_legal_document_validation_and_unknown_kind(client):
    unknown = client.get("/api/v1/legal-documents/unknown")
    assert unknown.status_code == 404

    with pytest.raises(ValidationError):
        LegalDocumentUpdate(title="Politique de confidentialité", content="trop court")
