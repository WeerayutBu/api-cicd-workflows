from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    app_name: str = "api-cicd-workflows"
    app_version: str = "1.1.0"
    git_sha: str = "dev"  # baked into the image at build time


settings = Settings()
