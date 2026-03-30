import asyncio
import logging
import io
import queue
import threading
from pathlib import Path
from typing import Optional, AsyncIterator

import numpy as np

log = logging.getLogger("zabian.voice")


class VoiceEngine:
    """
    STT: faster-whisper (local) for speech transcription.
    TTS: piper (local) / ElevenLabs (cloud) for speech synthesis.
    """

    def __init__(self, settings):
        self.settings = settings
        self._stt_model = None
        self._tts_ready = False
        self._audio_buffer: list[bytes] = []
        self._lock = asyncio.Lock()

    async def initialize(self):
        await asyncio.gather(
            self._init_stt(),
            self._init_tts(),
        )

    async def _init_stt(self):
        try:
            from faster_whisper import WhisperModel
            model_size = self.settings.stt_model_size
            log.info(f"Loading Whisper model: {model_size}...")
            loop = asyncio.get_event_loop()
            self._stt_model = await loop.run_in_executor(
                None,
                lambda: WhisperModel(model_size, device="cpu", compute_type="int8"),
            )
            log.info("STT (Whisper) ready.")
        except ImportError:
            log.warning("faster-whisper not installed. STT unavailable.")
        except Exception as e:
            log.error(f"STT init error: {e}")

    async def _init_tts(self):
        engine = self.settings.tts_engine if hasattr(self.settings, "tts_engine") else "piper"
        try:
            log.info(f"TTS engine: {engine}")
            self._tts_ready = True
        except Exception as e:
            log.error(f"TTS init error: {e}")

    async def shutdown(self):
        self._stt_model = None

    async def transcribe_pcm(self, pcm_bytes: bytes) -> Optional[str]:
        """Transcribe raw PCM int16 bytes to text."""
        if not self._stt_model:
            return None
        if len(pcm_bytes) < 3200:  # < 0.1 seconds
            return None

        try:
            loop = asyncio.get_event_loop()
            audio_array = np.frombuffer(pcm_bytes, dtype=np.int16).astype(np.float32) / 32768.0

            def _run():
                segments, _ = self._stt_model.transcribe(
                    audio_array,
                    language=self.settings.stt_language,
                    beam_size=5,
                    vad_filter=True,
                    vad_parameters={"min_silence_duration_ms": 300},
                )
                return " ".join(s.text.strip() for s in segments).strip()

            result = await loop.run_in_executor(None, _run)
            return result if result else None
        except Exception as e:
            log.error(f"Transcription error: {e}")
            return None

    async def synthesize(self, text: str, engine: str = "piper") -> Optional[bytes]:
        """Convert text to speech audio bytes (WAV)."""
        if not text.strip():
            return None

        if engine == "elevenlabs" and self.settings.elevenlabs_api_key:
            return await self._tts_elevenlabs(text)
        elif engine == "piper":
            return await self._tts_piper(text)
        else:
            return await self._tts_system(text)

    async def _tts_piper(self, text: str) -> Optional[bytes]:
        try:
            import subprocess
            piper_path = self.settings.piper_model_path
            if not piper_path or not Path(piper_path).parent.exists():
                log.warning("Piper model path not configured. Set PIPER_MODEL_PATH in .env")
                return None

            proc = await asyncio.create_subprocess_exec(
                "piper",
                "--model", piper_path,
                "--output_raw",
                stdin=asyncio.subprocess.PIPE,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.DEVNULL,
            )
            stdout, _ = await proc.communicate(text.encode())
            return stdout if stdout else None
        except FileNotFoundError:
            log.warning("Piper binary not found. Install piper-tts.")
            return None
        except Exception as e:
            log.error(f"Piper TTS error: {e}")
            return None

    async def _tts_elevenlabs(self, text: str) -> Optional[bytes]:
        try:
            import httpx
            async with httpx.AsyncClient() as client:
                resp = await client.post(
                    "https://api.elevenlabs.io/v1/text-to-speech/EXAVITQu4vr4xnSDxMaL",
                    headers={
                        "xi-api-key": self.settings.elevenlabs_api_key,
                        "Content-Type": "application/json",
                    },
                    json={
                        "text": text,
                        "model_id": "eleven_monolingual_v1",
                        "voice_settings": {"stability": 0.5, "similarity_boost": 0.75},
                    },
                    timeout=15,
                )
                return resp.content if resp.status_code == 200 else None
        except Exception as e:
            log.error(f"ElevenLabs TTS error: {e}")
            return None

    async def _tts_system(self, text: str) -> Optional[bytes]:
        """Last-resort system TTS via espeak."""
        try:
            proc = await asyncio.create_subprocess_exec(
                "espeak", "-w", "/tmp/zabian_tts.wav", text,
                stdout=asyncio.subprocess.DEVNULL,
                stderr=asyncio.subprocess.DEVNULL,
            )
            await proc.wait()
            wav_path = Path("/tmp/zabian_tts.wav")
            return wav_path.read_bytes() if wav_path.exists() else None
        except Exception:
            return None

    async def buffer_voice_chunk(self, chunk: bytes):
        async with self._lock:
            self._audio_buffer.append(chunk)

    async def flush_voice_buffer(self) -> Optional[str]:
        async with self._lock:
            if not self._audio_buffer:
                return None
            combined = b"".join(self._audio_buffer)
            self._audio_buffer.clear()

        return await self.transcribe_pcm(combined)

    def clear_buffer(self):
        self._audio_buffer.clear()
