from fastapi import APIRouter, Request, HTTPException
from pydantic import BaseModel
from typing import Optional

router = APIRouter()

_android_agent = None


async def _get_android(request: Request):
    global _android_agent
    if _android_agent is None:
        from agents.android_agent import AndroidAgent
        _android_agent = AndroidAgent()
        await _android_agent.initialize()
    return _android_agent


class ChatRequest(BaseModel):
    message: str
    history: list[dict] = []
    provider: str = "ollama"
    model: Optional[str] = None
    temperature: float = 0.85
    use_agents: bool = True


class AndroidCommandRequest(BaseModel):
    intent: str
    params: dict = {}


@router.get("/health")
async def health(request: Request):
    zabian = request.app.state.zabian
    return await zabian.get_status()


@router.get("/memory/list")
async def memory_list(request: Request, limit: int = 50):
    zabian = request.app.state.zabian
    memories = await zabian.memory.list_memories(limit=limit)
    return {"memories": memories}


@router.get("/memory/count")
async def memory_count(request: Request):
    zabian = request.app.state.zabian
    count = await zabian.memory.count()
    return {"count": count}


@router.delete("/memory/clear")
async def memory_clear(request: Request):
    zabian = request.app.state.zabian
    json_path = zabian.settings.data_dir / "memory.json"
    if json_path.exists():
        json_path.unlink()
    return {"status": "cleared"}


@router.get("/config")
async def get_config(request: Request):
    zabian = request.app.state.zabian
    return {
        "ollama_model": zabian.settings.ollama_model,
        "ollama_host": zabian.settings.ollama_host,
        "stt_model": zabian.settings.stt_model_size,
        "version": zabian.settings.app_version,
    }


@router.get("/personality")
async def get_personality(request: Request):
    zabian = request.app.state.zabian
    return {
        "user_name": zabian.personality.user_name,
    }


# ================================================================
# ANDROID ENDPOINTS
# ================================================================

@router.get("/android/status")
async def android_status(request: Request):
    android = await _get_android(request)
    return await android.get_device_status()


@router.get("/android/devices")
async def android_devices(request: Request):
    android = await _get_android(request)
    await android.adb.refresh_devices()
    devices = android.adb.devices
    return {
        "devices": [
            {"serial": d.serial, "state": d.state, "model": d.model}
            for d in devices
        ],
        "active": android.adb.device_serial,
    }


@router.post("/android/command")
async def android_command(request: Request, body: AndroidCommandRequest):
    android = await _get_android(request)
    if not android.adb.connected:
        await android.adb.refresh_devices()
    result = await android.handle_intent(body.intent, body.params)
    return {"result": result}


@router.get("/android/screenshot")
async def android_screenshot(request: Request):
    from fastapi.responses import Response
    android = await _get_android(request)
    ok, msg, data = await android.screenshot()
    if ok and data:
        return Response(content=data, media_type="image/png")
    raise HTTPException(status_code=500, detail=msg)


@router.get("/android/battery")
async def android_battery(request: Request):
    android = await _get_android(request)
    return await android._get_battery()


@router.get("/android/notifications")
async def android_notifications(request: Request):
    android = await _get_android(request)
    notifs = await android.get_notifications()
    return {"notifications": notifs}


@router.get("/android/sms")
async def android_sms(request: Request, count: int = 10):
    android = await _get_android(request)
    msgs = await android.get_sms(count=count)
    return {"messages": msgs}


@router.get("/android/apps")
async def android_apps(request: Request, system: bool = False):
    android = await _get_android(request)
    apps = await android.list_installed_apps(include_system=system)
    return {"apps": apps}


@router.get("/android/contacts")
async def android_contacts(request: Request, search: str = "", limit: int = 20):
    android = await _get_android(request)
    contacts = await android.get_contacts(search=search, limit=limit)
    return {"contacts": contacts}


@router.post("/android/wifi-adb")
async def android_wifi_adb(request: Request):
    android = await _get_android(request)
    ok, ip = await android.enable_wifi_adb()
    return {"success": ok, "ip": ip, "command": f"adb connect {ip}:5555" if ok else ""}


@router.post("/android/select-device")
async def android_select_device(request: Request, serial: str):
    android = await _get_android(request)
    android.adb.set_device(serial)
    return {"active": serial}


# ================================================================
# LAPTOP PAIRING
# ================================================================

@router.get("/pair")
async def pair_qr():
    """
    Returns a PNG QR code encoding the mobile WebSocket URL.
    Flutter scans this to auto-configure the backend connection.
    """
    import io
    import socket
    from fastapi.responses import JSONResponse, Response

    try:
        hostname = socket.gethostname()
        host_ip = socket.gethostbyname(hostname)
    except Exception:
        host_ip = "127.0.0.1"

    ws_url = f"ws://{host_ip}:8000/ws/mobile"
    api_url = f"http://{host_ip}:8000"

    try:
        import qrcode  # type: ignore
        qr = qrcode.QRCode(box_size=7, border=2, error_correction=qrcode.constants.ERROR_CORRECT_L)
        qr.add_data(ws_url)
        qr.make(fit=True)
        img = qr.make_image(fill_color="#00F0FF", back_color="#0A0A0A")
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        return Response(
            content=buf.getvalue(),
            media_type="image/png",
            headers={
                "X-WS-URL": ws_url,
                "X-API-URL": api_url,
                "X-Host": host_ip,
            },
        )
    except ImportError:
        return JSONResponse({"ws_url": ws_url, "api_url": api_url, "host": host_ip})


@router.get("/pair/info")
async def pair_info():
    """Plain JSON pair info (used by Flutter to auto-fill settings)."""
    import socket
    try:
        host_ip = socket.gethostbyname(socket.gethostname())
    except Exception:
        host_ip = "127.0.0.1"
    return {
        "ws_url": f"ws://{host_ip}:8000/ws/mobile",
        "api_url": f"http://{host_ip}:8000",
        "host": host_ip,
        "port": 8000,
    }

