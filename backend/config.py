from pydantic_settings import BaseSettings
from pydantic import Field
from pathlib import Path
import os


class Settings(BaseSettings):
    # ---- App ----
    app_name: str = "ZABIAN"
    app_version: str = "0.1.0"
    debug: bool = Field(default=False, env="ZABIAN_DEBUG")

    # ---- Paths ----
    data_dir: Path = Field(default=Path.home() / ".zabian" / "data", env="ZABIAN_DATA_DIR")
    memory_dir: Path = Field(default=Path.home() / ".zabian" / "memory", env="ZABIAN_MEMORY_DIR")
    models_dir: Path = Field(default=Path.home() / ".zabian" / "models", env="ZABIAN_MODELS_DIR")

    # ---- AI: Ollama (local) ----
    ollama_host: str = Field(default="http://localhost:11434", env="OLLAMA_HOST")
    ollama_model: str = Field(default="llama3.1:8b", env="OLLAMA_MODEL")
    ollama_timeout: int = Field(default=120, env="OLLAMA_TIMEOUT")

    # ---- AI: Cloud fallbacks ----
    openai_api_key: str = Field(default="", env="OPENAI_API_KEY")
    openai_model: str = Field(default="gpt-4o-mini", env="OPENAI_MODEL")

    anthropic_api_key: str = Field(default="", env="ANTHROPIC_API_KEY")
    anthropic_model: str = Field(default="claude-opus-4-5", env="ANTHROPIC_MODEL")

    groq_api_key: str = Field(default="", env="GROQ_API_KEY")
    groq_model: str = Field(default="llama-3.3-70b-versatile", env="GROQ_MODEL")

    google_api_key: str = Field(default="", env="GOOGLE_API_KEY")
    google_model: str = Field(default="gemini-1.5-flash", env="GOOGLE_MODEL")

    elevenlabs_api_key: str = Field(default="", env="ELEVENLABS_API_KEY")

    # ---- Memory ----
    chroma_persist_dir: Path = Field(default=Path.home() / ".zabian" / "chroma", env="ZABIAN_CHROMA_DIR")
    memory_top_k: int = Field(default=5, env="MEMORY_TOP_K")
    max_context_messages: int = Field(default=20, env="MAX_CONTEXT_MESSAGES")

    # ---- Voice ----
    piper_model_path: str = Field(default="", env="PIPER_MODEL_PATH")
    stt_model_size: str = Field(default="base", env="STT_MODEL_SIZE")
    stt_language: str = Field(default="en", env="STT_LANGUAGE")
    audio_sample_rate: int = Field(default=16000)

    # ---- Security ----
    encrypt_memory: bool = Field(default=True, env="ENCRYPT_MEMORY")
    secret_key: str = Field(
        default="zabian-secret-change-this-in-production-please",
        env="ZABIAN_SECRET_KEY"
    )

    model_config = {"env_file": ".env", "env_file_encoding": "utf-8"}

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.data_dir.mkdir(parents=True, exist_ok=True)
        self.memory_dir.mkdir(parents=True, exist_ok=True)
        self.models_dir.mkdir(parents=True, exist_ok=True)
        self.chroma_persist_dir.mkdir(parents=True, exist_ok=True)


settings = Settings()
