from fastapi import APIRouter

from src.api.core.config import settings

router = APIRouter(tags=["ops"])


@router.get("/api/version")
def version() -> dict[str, str]:
    return {
        "name": settings.app_name,
        "version": settings.app_version,
        "git_sha": settings.git_sha,
    }
