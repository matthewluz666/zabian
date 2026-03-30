from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.websockets import WebSocket
from contextlib import asynccontextmanager
import asyncio
import logging

from config import settings
from core.zabian_core import ZabianCore
from agents.android_agent import AndroidAgent
from api.routes import router as api_router
from api.websocket_handler import websocket_endpoint
from api.mobile_ws import mobile_websocket_endpoint

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
log = logging.getLogger("zabian")

zabian_core: ZabianCore = None   # type: ignore
android_agent: AndroidAgent = None  # type: ignore


@asynccontextmanager
async def lifespan(app: FastAPI):
    global zabian_core, android_agent

    log.info("ZABIAN core initializing...")
    zabian_core = ZabianCore(settings)
    await zabian_core.initialize()
    app.state.zabian = zabian_core

    log.info("Initializing Android agent...")
    android_agent = AndroidAgent()
    adb_ok = await android_agent.initialize()
    app.state.android = android_agent
    if adb_ok and android_agent.adb.connected:
        log.info(f"Android device connected: {android_agent.adb.device_serial}")
    else:
        log.info("Android agent ready — no device connected yet.")

    from api import routes as route_module
    route_module._android_agent = android_agent

    log.info("ZABIAN online. The constellation watches.")
    yield
    log.info("ZABIAN shutting down...")
    await zabian_core.shutdown()


app = FastAPI(
    title="ZABIAN",
    description="The constellation that watches over you.",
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
        "agents": True,
        "ollama": getattr(core, "ollama_ready", False),
    }


@app.websocket("/ws/zabian")
async def ws_desktop(websocket: WebSocket):
    await websocket_endpoint(websocket, app.state.zabian)


@app.websocket("/ws/mobile")
async def ws_mobile(websocket: WebSocket):
    await mobile_websocket_endpoint(websocket, app.state.zabian)
