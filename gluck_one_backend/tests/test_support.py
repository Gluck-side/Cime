from sqlalchemy import select

from app.models import AdminAuditLog, PlatformSetting, Role


def test_support_contact_is_public_but_unset_until_explicitly_configured(client):
    response = client.get("/api/v1/support/contact")
    assert response.status_code == 200
    assert response.json() == {"configured": False, "whatsapp_number": None}


def test_only_super_admin_can_configure_whatsapp_support_and_changes_are_audited(client, database):
    ordinary_admin = client.current_user
    ordinary_admin.role = Role.admin
    db = database()
    stored = db.get(type(ordinary_admin), ordinary_admin.id)
    stored.role = Role.admin
    db.commit()
    db.close()

    denied = client.put("/api/v1/admin/support/contact", json={"whatsapp_number": "+22670123456"})
    assert denied.status_code == 403

    ordinary_admin.role = Role.super_admin
    db = database()
    stored = db.get(type(ordinary_admin), ordinary_admin.id)
    stored.role = Role.super_admin
    db.commit()
    db.close()

    saved = client.put("/api/v1/admin/support/contact", json={"whatsapp_number": "+22670123456"})
    assert saved.status_code == 200, saved.text
    assert saved.json() == {"configured": True, "whatsapp_number": "+22670123456"}
    assert client.get("/api/v1/support/contact").json() == saved.json()

    db = database()
    setting = db.get(PlatformSetting, "support_whatsapp_number")
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "platform.support_whatsapp.updated"))
    assert setting.value == "+22670123456" and setting.updated_by == ordinary_admin.id
    assert audit.actor_id == ordinary_admin.id
    assert audit.old_value is None
    assert audit.new_value == {"whatsapp_number": "+22670123456"}
    db.close()

    invalid = client.put("/api/v1/admin/support/contact", json={"whatsapp_number": "0701234567"})
    assert invalid.status_code == 422
