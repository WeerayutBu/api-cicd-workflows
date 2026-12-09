from fastapi import FastAPI

from src.api.core.config import settings
from src.api.routers import health, score, version

app = FastAPI(title=settings.app_name, version=settings.app_version)

app.include_router(health.router)
app.include_router(version.router)
app.include_router(score.router)
