from importlib import import_module
from types import SimpleNamespace

from sqlalchemy.exc import SQLAlchemyError

from app.db import Base, get_db
from app.main import REQUIRED_READINESS_TABLES, app


def test_readiness_covers_every_registered_application_table():
    assert REQUIRED_READINESS_TABLES == set(Base.metadata.tables)


def test_readiness_rejects_missing_subscription_payment_table(client, monkeypatch):
    main_module = import_module("app.main")

    class IncompleteDatabase:
        def execute(self, *_args, **_kwargs):
            return None

        def get_bind(self):
            return object()

    available_tables = REQUIRED_READINESS_TABLES - {"subscription_payments"}
    monkeypatch.setattr(main_module, "inspect", lambda _bind: SimpleNamespace(
        get_table_names=lambda: sorted(available_tables),
    ))
    app.dependency_overrides[get_db] = lambda: IncompleteDatabase()
    try:
        response = client.get("/ready")
    finally:
        app.dependency_overrides.pop(get_db, None)

    assert response.status_code == 503
    assert response.json() == {"detail": {
        "status": "not_ready", "database": "schema_incomplete"}}


def test_readiness_reports_database_reachable(client):
    response = client.get("/ready")
    assert response.status_code == 200
    assert response.json() == {"status": "ready", "database": "reachable"}


def test_readiness_fails_closed_without_disclosing_database_details(client):
    class UnavailableDatabase:
        def execute(self, *_args, **_kwargs):
            raise SQLAlchemyError("private connection detail")

    app.dependency_overrides[get_db] = lambda: UnavailableDatabase()
    try:
        response = client.get("/ready")
    finally:
        app.dependency_overrides.pop(get_db, None)
    assert response.status_code == 503
    assert response.json() == {"detail": {
        "status": "not_ready", "database": "unavailable"}}
    assert "private connection detail" not in response.text


def test_readiness_rejects_schema_without_marketplace_migrations(client, monkeypatch):
    main_module = import_module("app.main")

    class IncompleteDatabase:
        def execute(self, *_args, **_kwargs):
            return None

        def get_bind(self):
            return object()

    monkeypatch.setattr(main_module, "inspect", lambda _bind: SimpleNamespace(
        get_table_names=lambda: ["profiles", "workspaces", "workspace_members",
            "workspace_domain_records", "subscription_plans", "payment_provider_settings"],
    ))
    app.dependency_overrides[get_db] = lambda: IncompleteDatabase()
    try:
        response = client.get("/ready")
    finally:
        app.dependency_overrides.pop(get_db, None)

    assert response.status_code == 503
    assert response.json() == {"detail": {
        "status": "not_ready", "database": "schema_incomplete"}}
