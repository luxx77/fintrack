from pathlib import Path
from pydantic_settings import BaseSettings

_BACKEND_DIR = Path(__file__).parent.parent.parent


class Settings(BaseSettings):
    WHISPER_MODEL: str = "small"
    WHISPER_LANGUAGE: str = "auto"
    OLLAMA_BASE_URL: str = "http://localhost:11434"
    OLLAMA_MODEL: str = "llama3.1:8b"
    MEDIA_DIR: str = "media"
    DB_PATH: str = "db.json"

    @property
    def WHISPER_MODEL_PATH(self) -> Path:
        return _BACKEND_DIR / "models" / f"faster-whisper-{self.WHISPER_MODEL}"

    class Config:
        env_file = ".env"


settings = Settings()
