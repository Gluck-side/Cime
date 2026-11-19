from sqlalchemy import select

from app.models import AdminAuditLog, PlatformSetting, Role


def test_support_contact_is_public_but_unset_until_explicitly_configured(client):
    response = client.get("/api/v1/support/contact")
    assert response.status_code == 200
    assert response.json() == {"configured": False, "whatsapp_number": None, "email": None}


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

    saved = client.put("/api/v1/admin/support/contact", json={
        "whatsapp_number": "+22670123456", "email": "support@example.com"})
    assert saved.status_code == 200, saved.text
    assert saved.json() == {"configured": True, "whatsapp_number": "+22670123456",
        "email": "support@example.com"}
    assert client.get("/api/v1/support/contact").json() == saved.json()

    db = database()
    setting = db.get(PlatformSetting, "support_whatsapp_number")
    email_setting = db.get(PlatformSetting, "support_email")
    audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "platform.support_whatsapp.updated"))
    email_audit = db.scalar(select(AdminAuditLog).where(
        AdminAuditLog.action == "platform.support_email.updated"))
    assert setting.value == "+22670123456" and setting.updated_by == ordinary_admin.id
    assert email_setting.value == "support@example.com" and email_setting.updated_by == ordinary_admin.id
    assert audit.actor_id == ordinary_admin.id
    assert audit.old_value is None
    assert audit.new_value == {"whatsapp_number": "+22670123456"}
    assert email_audit.new_value == {"email": "support@example.com"}
    db.close()

    invalid = client.put("/api/v1/admin/support/contact", json={"whatsapp_number": "0701234567"})
    assert invalid.status_code == 422
    invalid_email = client.put("/api/v1/admin/support/contact", json={"email": "adresse invalide"})
    assert invalid_email.status_code == 422


def test_partial_support_contact_update_preserves_unmentioned_field(client, database):
    owner = client.current_user
    owner.role = Role.super_admin
    db = database()
    db.get(type(owner), owner.id).role = Role.super_admin
    db.add(PlatformSetting(key="support_email", value="owner@example.com", updated_by=owner.id))
    db.commit()
    db.close()

    saved = client.put("/api/v1/admin/support/contact", json={
        "whatsapp_number": "+22670123456"})
    assert saved.status_code == 200, saved.text
    assert saved.json()["email"] == "owner@example.com"

    email_update = client.put("/api/v1/admin/support/contact", json={"email": None})
    assert email_update.status_code == 200, email_update.text
    assert email_update.json() == {"configured": True,
        "whatsapp_number": "+22670123456", "email": None}

    db = database()
    assert db.get(PlatformSetting, "support_email") is None
    assert db.get(PlatformSetting, "support_whatsapp_number").value == "+22670123456"
    db.close()
