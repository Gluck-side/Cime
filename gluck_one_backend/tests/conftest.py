import os
import uuid

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

os.environ.setdefault("SUPABASE_URL", "https://test-project.supabase.co")
os.environ.setdefault("SUPABASE_JWT_ISSUER", "https://test-project.supabase.co/auth/v1")
os.environ.setdefault("SUPABASE_JWT_MODE", "hs256_legacy")
os.environ.setdefault("SUPABASE_JWT_SECRET", "test-only-secret-key-with-32-bytes-or-more")
os.environ.setdefault("SUPABASE_SESSION_VALIDATION", "local")

from app.auth import current_profile
from app.db import Base, get_db
from app.main import app
from app.models import Profile, Role


@pytest.fixture
def database():
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    Base.metadata.create_all(engine)
    factory = sessionmaker(bind=engine, expire_on_commit=False)
    yield factory
    Base.metadata.drop_all(engine)
    engine.dispose()


@pytest.fixture
def client(database):
    current_user = Profile(id=uuid.uuid4(), role=Role.merchant)
    db = database()
    db.add(current_user)
    db.commit()
    db.close()
    app.dependency_overrides[current_profile] = lambda: current_user
    def override_db():
        db = database()
        try:
            yield db
        finally:
            db.close()
    app.dependency_overrides[get_db] = override_db
    with TestClient(app) as test_client:
        test_client.current_user = current_user
        yield test_client
    app.dependency_overrides.clear()
