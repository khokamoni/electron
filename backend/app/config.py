from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    database_url: str = "postgresql+asyncpg://electguard:change_me_strong_password@localhost:5432/electguard"
    jwt_secret: str = "CHANGE_ME_DEV_ONLY_SECRET"
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 720
    cors_origins: str = "*"
    livekit_url: str = "ws://localhost:7880"
    livekit_api_key: str = "devkey"
    livekit_api_secret: str = "CHANGE_ME_LIVEKIT_API_SECRET_32_CHARS_MIN"

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
