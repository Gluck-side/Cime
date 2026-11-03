from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.routers import router
from app.admin import router as admin_router
from app.assistant_routes import router as assistant_router
from app.sync_routes import router as sync_router
from app.payment_routes import router as payment_router

app = FastAPI(title="GLUCK ONE API", version="0.1.0")
app.add_middleware(CORSMiddleware, allow_origins=settings().cors_origins,
    allow_credentials=True, allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "X-Webhook-Hash"])
app.include_router(router)
app.include_router(admin_router)
app.include_router(assistant_router)
app.include_router(sync_router)
app.include_router(payment_router)


@app.get("/health", tags=["santé"])
def health() -> dict[str, str]:
    return {"status": "ok"}
