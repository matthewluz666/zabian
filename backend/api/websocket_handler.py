from fastapi import WebSocket, WebSocketDisconnect
import json
import logging
import asyncio
from agents.orchestrator import AgentOrchestrator

log = logging.getLogger("zabian.ws")


async def websocket_endpoint(websocket: WebSocket, zabian_core):
    await websocket.accept()
    log.info(f"WebSocket connected: {websocket.client}")

    orchestrator = AgentOrchestrator(zabian_core)
    conversation_history: list[dict] = []
    voice_session_active = False

    async def send_json(data: dict):
        try:
            await websocket.send_text(json.dumps(data))
        except Exception:
            pass

    async def handle_agent_action(agent: str, action: str, status: str):
        await send_json({
            "type": "agent_action",
            "data": {"agent": agent, "action": action, "status": status},
        })

    try:
        while True:
            # Handle both text (JSON) and binary (PCM audio) messages
            try:
                data = await asyncio.wait_for(websocket.receive(), timeout=60)
            except asyncio.TimeoutError:
                await send_json({"type": "ping", "data": {}})
                continue

            if data["type"] == "websocket.disconnect":
                break

            # ---- Binary: voice audio chunk ----
            if "bytes" in data and data["bytes"]:
                raw = data["bytes"]
                await zabian_core.voice.buffer_voice_chunk(raw)
                continue

            # ---- Text: JSON message ----
            if "text" not in data or not data["text"]:
                continue

            try:
                msg = json.loads(data["text"])
            except json.JSONDecodeError:
                continue

            msg_type = msg.get("type")
            msg_data = msg.get("data", {})

            # ---- Ping/Pong ----
            if msg_type == "ping":
                await send_json({"type": "pong", "data": {}})
                continue

            # ---- Voice stream control ----
            if msg_type == "voice_chunk":
                if msg_data.get("start"):
                    voice_session_active = True
                    zabian_core.voice.clear_buffer()
                    await send_json({"type": "orb_state", "data": {"mode": "listening"}})

                elif msg_data.get("end") and voice_session_active:
                    voice_session_active = False
                    await send_json({"type": "orb_state", "data": {"mode": "thinking"}})

                    transcript = await zabian_core.voice.flush_voice_buffer()
                    if transcript:
                        await send_json({
                            "type": "transcription",
                            "data": {"text": transcript},
                        })
                        # Process as chat message
                        await _process_chat(
                            websocket, orchestrator, zabian_core,
                            transcript, conversation_history,
                            msg_data.get("config", {}), send_json,
                            handle_agent_action,
                        )
                    else:
                        await send_json({"type": "orb_state", "data": {"mode": "idle"}})
                continue

            # ---- Chat message ----
            if msg_type == "chat":
                message = msg_data.get("message", "").strip()
                if not message:
                    continue

                config = msg_data.get("config", {})
                await _process_chat(
                    websocket, orchestrator, zabian_core,
                    message, conversation_history,
                    config, send_json, handle_agent_action,
                )

    except WebSocketDisconnect:
        log.info(f"WebSocket disconnected: {websocket.client}")
    except Exception as e:
        log.error(f"WebSocket error: {e}", exc_info=True)
    finally:
        log.info("WebSocket session ended.")


async def _process_chat(
    websocket, orchestrator, zabian_core,
    message: str, conversation_history: list,
    config: dict, send_json, handle_agent_action,
):
    await send_json({"type": "orb_state", "data": {"mode": "thinking"}})

    # Learn from message
    zabian_core.personality.update_from_message(message)

    full_response = []

    try:
        await send_json({"type": "response_start", "data": {"agent": "zabian"}})

        async for chunk in orchestrator.run(
            message=message,
            history=conversation_history,
            config=config,
            on_agent_action=handle_agent_action,
        ):
            if chunk:
                full_response.append(chunk)
                await send_json({"type": "response_chunk", "data": {"chunk": chunk}})

        response_text = "".join(full_response)

        # Update conversation history
        conversation_history.append({"role": "user", "content": message})
        conversation_history.append({"role": "assistant", "content": response_text})

        # Trim history to avoid context bloat
        if len(conversation_history) > 40:
            conversation_history[:] = conversation_history[-40:]

        await send_json({"type": "response_end", "data": {}})
        await send_json({"type": "orb_state", "data": {"mode": "idle"}})

        # TTS synthesis (non-blocking)
        tts_engine = config.get("tts_engine", "piper")
        asyncio.create_task(
            _synthesize_and_send(websocket, zabian_core, response_text, tts_engine, send_json)
        )

    except Exception as e:
        log.error(f"Chat processing error: {e}", exc_info=True)
        await send_json({
            "type": "error",
            "data": {"message": str(e)},
        })
        await send_json({"type": "orb_state", "data": {"mode": "error"}})


async def _synthesize_and_send(websocket, zabian_core, text: str, engine: str, send_json):
    try:
        # Only synthesize reasonable lengths
        synth_text = text[:500] if len(text) > 500 else text
        audio_bytes = await zabian_core.voice.synthesize(synth_text, engine=engine)
        if audio_bytes:
            import base64
            audio_b64 = base64.b64encode(audio_bytes).decode()
            await send_json({
                "type": "audio_chunk",
                "data": {"audio": audio_b64, "format": "wav"},
            })
    except Exception as e:
        log.warning(f"TTS synthesis failed (non-critical): {e}")
