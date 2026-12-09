from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_name: str = "api-cicd-workflows"
    app_version: str = "1.1.0"
    app_env: str = "local"
    git_sha: str = "dev"


settings = Settings()
