"""
ZABIAN — Cloud Backend Entry Point
Runs on Railway / Render / Fly.io
No ADB, no local Whisper, no Ollama — TC53 handles STT locally,
AI runs via Groq/OpenAI/Anthropic cloud APIs.
"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.websockets import WebSocket
from contextlib import asynccontextmanager
import logging
import os

from config import Settings
from core.zabian_core import ZabianCore
from api.routes import router as api_router
from api.websocket_handler import websocket_endpoint

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
log = logging.getLogger("zabian.cloud")

zabian_core: ZabianCore = None  # type: ignore


@asynccontextmanager
async def lifespan(app: FastAPI):
    global zabian_core

    log.info("ZABIAN Cloud initializing...")
    settings = Settings(
        data_dir=os.getenv("ZABIAN_DATA_DIR", "/data"),
        memory_dir=os.getenv("ZABIAN_MEMORY_DIR", "/data/memory"),
        chroma_persist_dir=os.getenv("ZABIAN_CHROMA_DIR", "/data/chroma"),
        models_dir=os.getenv("ZABIAN_MODELS_DIR", "/data/models"),
    )
    zabian_core = ZabianCore(settings)
    await zabian_core.initialize()
    app.state.zabian = zabian_core

    provider = _detect_provider(settings)
    log.info(f"ZABIAN Cloud online. AI provider: {provider}")
    log.info("The constellation watches — from the cloud.")
    yield
    await zabian_core.shutdown()


def _detect_provider(settings: Settings) -> str:
    if settings.groq_api_key:
        return f"Groq ({settings.groq_model})"
    if settings.openai_api_key:
        return f"OpenAI ({settings.openai_model})"
    if settings.anthropic_api_key:
        return f"Anthropic ({settings.anthropic_model})"
    return "No provider configured — add API keys in Railway env vars"


app = FastAPI(
    title="ZABIAN Cloud",
    description="The constellation that watches over you — cloud edition.",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(api_router, prefix="/api")


@app.get("/health")
async def health():
    core: ZabianCore = app.state.zabian
    return {
        "status": "ok",
        "version": "1.0.0",
        "mode": "cloud",
        "agents": True,
        "ollama": False,
        "providers": {
            "groq": bool(core.settings.groq_api_key),
            "openai": bool(core.settings.openai_api_key),
            "anthropic": bool(core.settings.anthropic_api_key),
        },
    }


@app.websocket("/ws/zabian")
async def ws_zabian(websocket: WebSocket):
    await websocket_endpoint(websocket, app.state.zabian)
