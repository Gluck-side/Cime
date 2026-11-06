from sqlalchemy.exc import SQLAlchemyError

from app.db import get_db
from app.main import app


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
