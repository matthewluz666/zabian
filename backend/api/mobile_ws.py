"""
Mobile WebSocket bridge for the Flutter ZABIAN app (Zebra TC53).
Each connection gets its own MobileSession with a dedicated Guardian gate.
"""
from __future__ import annotations

import asyncio
import json
import logging
from typing import Any

from fastapi import WebSocket, WebSocketDisconnect

from agents.guardian_agent import GuardianAgent
from agents.orchestrator import AgentOrchestrator

log = logging.getLogger("zabian.mobile_ws")


async def mobile_websocket_endpoint(websocket: WebSocket, core: Any) -> None:
    session = MobileSession(websocket, core)
    await session.run()


class MobileSession:
    """
    Per-connection state for a mobile WebSocket client.
    Owns: GuardianAgent, AgentOrchestrator, conversation history.
    """

    def __init__(self, ws: WebSocket, core: Any) -> None:
        self.ws = ws
        self.core = core
        self.guardian = GuardianAgent()
        self.guardian.wire(self._send)
        self.orchestrator = AgentOrchestrator(core)
        self._history: list[dict] = []

    # ── Main loop ────────────────────────────────────────────────────────────

    async def run(self) -> None:
        await self.ws.accept()
        log.info(f"Mobile connected: {self.ws.client}")
        try:
            while True:
                raw = await self.ws.receive_text()
                try:
                    msg = json.loads(raw)
                except json.JSONDecodeError:
                    continue
                # Handle permission_response synchronously (resolves a waiting Future)
                # Everything else can be spawned as a task
                t = msg.get("type", "")
                if t == "permission_response":
                    data = msg.get("data", {})
                    self.guardian.resolve(
                        data.get("id", ""),
                        bool(data.get("approved", False)),
                    )
                else:
                    asyncio.create_task(self._dispatch(msg))
        except WebSocketDisconnect:
            log.info(f"Mobile disconnected: {self.ws.client}")
        except Exception as e:
            log.error(f"Mobile WS fatal: {e}")

    # ── Dispatcher ───────────────────────────────────────────────────────────

    async def _dispatch(self, msg: dict) -> None:
        t = msg.get("type", "")
        data = msg.get("data", {})
        try:
            if t == "ping":
                await self._send({"type": "pong"})
            elif t == "chat":
                await self._handle_chat(data)
            elif t == "barcode":
                await self._handle_barcode(data)
            elif t == "voice_chunk":
                await self._handle_voice_chunk(data)
            elif t == "get_status":
                await self._send_status()
        except Exception as e:
            log.error(f"Dispatch error [{t}]: {e}")
            await self._send({"type": "error", "data": {"message": str(e)}})

    # ── Chat ─────────────────────────────────────────────────────────────────

    async def _handle_chat(self, data: dict) -> None:
        message = data.get("message", "").strip()
        if not message:
            return

        cfg = data.get("config", {})
        use_agents = cfg.get("use_agents", True)

        await self._send({"type": "orb_state", "data": {"mode": "thinking"}})
        await self._send({"type": "response_start", "data": {"agent": "zabian"}})

        try:
            full_response: list[str] = []

            if use_agents:
                async for chunk in self.orchestrator.run(
                    message=message,
                    history=self._history[-20:],
                    config=cfg,
                    on_agent_action=self._on_agent_action,
                    guardian=self.guardian,
                ):
                    full_response.append(chunk)
                    await self._send({"type": "response_chunk", "data": {"chunk": chunk}})
            else:
                async for chunk in self.core.chat_stream(
                    message=message,
                    conversation_history=self._history[-20:],
                    provider=cfg.get("provider", "ollama"),
                    model=cfg.get("model"),
                    temperature=cfg.get("temperature", 0.85),
                ):
                    full_response.append(chunk)
                    await self._send({"type": "response_chunk", "data": {"chunk": chunk}})

            await self._send({"type": "response_end", "data": {}})
            await self._send({"type": "orb_state", "data": {"mode": "idle"}})

            # Persist history
            self._history.append({"role": "user", "content": message})
            self._history.append({"role": "assistant", "content": "".join(full_response)})
            if len(self._history) > 40:
                self._history = self._history[-40:]

        except Exception as e:
            log.error(f"Chat error: {e}")
            await self._send({"type": "response_chunk", "data": {"chunk": f"\n\nError: {e}"}})
            await self._send({"type": "response_end", "data": {}})
            await self._send({"type": "orb_state", "data": {"mode": "error"}})

    # ── Barcode ──────────────────────────────────────────────────────────────

    async def _handle_barcode(self, data: dict) -> None:
        barcode = data.get("barcode", "").strip()
        btype = data.get("type", "UNKNOWN")
        if not barcode:
            return
        prompt = (
            f'I just scanned a barcode: "{barcode}" (symbology: {btype}). '
            "Give me a brief, useful analysis and any recommended actions."
        )
        await self._handle_chat({"message": prompt, "config": {"use_agents": True}})

    # ── Voice chunk ──────────────────────────────────────────────────────────

    async def _handle_voice_chunk(self, data: dict) -> None:
        audio_b64 = data.get("audio", "")
        if not audio_b64:
            return
        if hasattr(self.core, "transcribe_audio"):
            try:
                text = await self.core.transcribe_audio(audio_b64)
                if text:
                    await self._send({"type": "transcription", "data": {"text": text}})
            except Exception as e:
                log.warning(f"Transcription error: {e}")

    # ── Status ───────────────────────────────────────────────────────────────

    async def _send_status(self) -> None:
        try:
            status = await self.core.get_status()
        except Exception:
            status = {"status": "ok", "version": "1.0.0", "ollama": False, "agents": True}
        status["agents"] = True
        await self._send({"type": "status", "data": status})

    # ── Helpers ──────────────────────────────────────────────────────────────

    async def _on_agent_action(self, agent: str, action: str, status: str) -> None:
        await self._send({
            "type": "agent_action",
            "data": {"agent": agent, "action": action, "status": status},
        })

    async def _send(self, payload: dict) -> None:
        try:
            await self.ws.send_text(json.dumps(payload))
        except Exception:
            pass
