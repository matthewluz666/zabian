"""
Guardian Agent — Permission gate for all Android control actions.
Sends a permission_request over WebSocket to the Flutter front-end
and waits up to 15 seconds for the user's YES/NO response.
"""
from __future__ import annotations

import asyncio
import logging
import uuid
from typing import Awaitable, Callable, Optional

log = logging.getLogger("zabian.guardian")

# ─── Human-readable action descriptions ──────────────────────────────────────

_DESC: dict[str, Callable[[dict], str]] = {
    "launch_app":        lambda p: f"Launch {p.get('app', 'an app').title()}",
    "kill_app":          lambda p: f"Force-stop {p.get('app', 'an app').title()}",
    "screenshot":        lambda _: "Take a screenshot of your device",
    "screen_record":     lambda p: f"Record screen for {p.get('duration', 10)}s",
    "screen_off":        lambda _: "Turn off the screen",
    "screen_on":         lambda _: "Wake up the screen",
    "tap":               lambda p: f"Tap at ({p.get('x', 0)}, {p.get('y', 0)})",
    "swipe":             lambda _: "Perform a swipe gesture",
    "type_text":         lambda p: f'Type: "{p.get("text", "")[:40]}"',
    "volume_up":         lambda p: f"Raise volume {p.get('steps', 1)} step(s)",
    "volume_down":       lambda p: f"Lower volume {p.get('steps', 1)} step(s)",
    "mute":              lambda _: "Mute the device",
    "media_play_pause":  lambda _: "Play / pause media",
    "media_next":        lambda _: "Skip to next track",
    "media_previous":    lambda _: "Go to previous track",
    "media_stop":        lambda _: "Stop media playback",
    "get_notifications": lambda _: "Read all notifications",
    "clear_notifications": lambda _: "Clear all notifications",
    "get_sms":           lambda p: f"Read your last {p.get('count', 5)} SMS messages",
    "send_sms":          lambda p: f"Send SMS to {p.get('name') or p.get('number', '??')}",
    "make_call":         lambda p: f"Call {p.get('name') or p.get('number', '??')}",
    "end_call":          lambda _: "End the current call",
    "answer_call":       lambda _: "Answer incoming call",
    "wifi_on":           lambda _: "Enable Wi-Fi",
    "wifi_off":          lambda _: "Disable Wi-Fi",
    "bluetooth_on":      lambda _: "Enable Bluetooth",
    "bluetooth_off":     lambda _: "Disable Bluetooth",
    "airplane_on":       lambda _: "Enable Airplane Mode",
    "airplane_off":      lambda _: "Disable Airplane Mode",
    "dnd_on":            lambda _: "Enable Do Not Disturb",
    "dnd_off":           lambda _: "Disable Do Not Disturb",
    "brightness":        lambda p: f"Set brightness to {round(p.get('level', 128)/255*100)}%",
    "wifi_adb":          lambda _: "Enable wireless ADB (developer feature)",
    "reboot":            lambda p: f"Reboot device ({p.get('mode', 'normal')} mode)",
    "shutdown":          lambda _: "Shut down the device",
    "open_url":          lambda p: f"Open: {p.get('url', '')[:60]}",
    "delete_file":       lambda p: f"Delete: {p.get('path', '')}",
    "install_apk":       lambda p: f"Install APK: {p.get('path', '')}",
    "set_clipboard":     lambda _: "Write to clipboard",
}

# Read-only — bypass guardian
_SAFE = {
    "get_battery", "get_status", "now_playing", "get_cpu_usage",
    "get_memory_info", "get_ip_address", "get_current_app",
    "get_running_apps", "list_files", "get_contacts",
}

SendFn = Callable[[dict], Awaitable[None]]


class GuardianAgent:
    """
    Intercepts all Android control actions and requests explicit user
    permission before proceeding. Timeout = 15 s → auto-deny.
    """

    def __init__(self) -> None:
        self._pending: dict[str, asyncio.Future] = {}
        self._send: Optional[SendFn] = None

    def wire(self, send_fn: SendFn) -> None:
        """Call once per WebSocket connection to wire the send callback."""
        self._send = send_fn

    def requires_permission(self, intent: str) -> bool:
        return intent not in _SAFE

    def describe(self, intent: str, params: dict) -> str:
        fn = _DESC.get(intent)
        if fn:
            try:
                return fn(params)
            except Exception:
                pass
        return intent.replace("_", " ").title()

    async def request(self, intent: str, params: dict) -> bool:
        """
        Request user permission via Flutter dialog.
        Returns True (approved) or False (denied / timed-out).
        """
        if not self.requires_permission(intent):
            return True

        if self._send is None:
            log.error("Guardian: no send callback — denying for safety.")
            return False

        req_id = uuid.uuid4().hex[:10]
        description = self.describe(intent, params)

        fut: asyncio.Future[bool] = asyncio.get_event_loop().create_future()
        self._pending[req_id] = fut

        await self._send({
            "type": "permission_request",
            "data": {
                "id": req_id,
                "description": description,
                "intent": intent,
            },
        })

        log.info(f"[Guardian] Awaiting: [{intent}] '{description}'")
        try:
            approved: bool = await asyncio.wait_for(
                asyncio.shield(fut), timeout=15.0
            )
        except asyncio.TimeoutError:
            approved = False
            log.warning(f"[Guardian] Timeout — auto-deny: {intent}")
        finally:
            self._pending.pop(req_id, None)

        log.info(f"[Guardian] {'APPROVED' if approved else 'DENIED'}: {intent}")
        return approved

    def resolve(self, req_id: str, approved: bool) -> None:
        """Called by mobile_ws when Flutter sends permission_response."""
        fut = self._pending.get(req_id)
        if fut and not fut.done():
            fut.set_result(approved)
        else:
            log.warning(f"[Guardian] Unknown/stale request id: {req_id}")
