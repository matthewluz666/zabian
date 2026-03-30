import logging
import asyncio
from typing import Optional, AsyncIterator
import httpx

from config import Settings
from .memory import MemoryEngine
from .personality import PersonalityEngine
from .voice_engine import VoiceEngine

log = logging.getLogger("zabian.core")

# Provider priority: best first
_PROVIDER_PRIORITY = ["anthropic", "groq", "openai", "ollama"]


class ZabianCore:
    """
    Central intelligence hub for ZABIAN.
    Auto-selects the best available AI provider.
    Priority: Claude (Anthropic) → Groq → OpenAI → Ollama
    """

    def __init__(self, settings: Settings):
        self.settings = settings
        self.memory = MemoryEngine(settings)
        self.personality = PersonalityEngine(settings)
        self.voice = VoiceEngine(settings)
        self._ollama_available = False
        self._active_provider: str = "none"
        self._active_model: str = "none"
        self._client = httpx.AsyncClient(timeout=settings.ollama_timeout)

    async def initialize(self):
        log.info("Initializing memory engine...")
        await self.memory.initialize()

        log.info("Initializing voice engine...")
        await self.voice.initialize()

        self._active_provider, self._active_model = self._detect_best_provider()
        log.info(f"✨ ZABIAN brain online — provider: {self._active_provider}, model: {self._active_model}")

        if self._active_provider == "ollama":
            self._ollama_available = await self._check_ollama()
            if not self._ollama_available:
                log.warning("Ollama not reachable — no provider available. Add an API key to .env")
                self._active_provider = "none"
        elif self._active_provider == "none":
            log.warning("No AI provider configured. Add ANTHROPIC_API_KEY to .env")

    def _detect_best_provider(self) -> tuple[str, str]:
        """Return (provider, model) for the best configured option."""
        if self.settings.anthropic_api_key:
            return "anthropic", self.settings.anthropic_model
        if self.settings.groq_api_key:
            return "groq", self.settings.groq_model
        if self.settings.openai_api_key:
            return "openai", self.settings.openai_model
        # Ollama as local fallback
        return "ollama", self.settings.ollama_model

    async def shutdown(self):
        await self._client.aclose()
        await self.memory.shutdown()
        await self.voice.shutdown()

    async def _check_ollama(self) -> bool:
        try:
            r = await self._client.get(f"{self.settings.ollama_host}/api/tags")
            return r.status_code == 200
        except Exception:
            return False

    @property
    def ollama_running(self) -> bool:
        return self._ollama_available

    @property
    def active_provider(self) -> str:
        return self._active_provider

    @property
    def active_model(self) -> str:
        return self._active_model

    async def chat_stream(
        self,
        message: str,
        conversation_history: list[dict],
        provider: Optional[str] = None,
        model: Optional[str] = None,
        temperature: float = 0.85,
        personality_config: Optional[dict] = None,
    ) -> AsyncIterator[str]:
        """
        Main chat method — streams response tokens.
        Uses best available provider unless explicitly overridden.
        """
        memories = await self.memory.search(message, top_k=self.settings.memory_top_k)

        self.personality.update_from_message(message)
        system_prompt = self.personality.build_system_prompt(
            memories=memories,
            personality_config=personality_config,
        )

        messages = [{"role": "system", "content": system_prompt}]
        messages.extend(conversation_history[-self.settings.max_context_messages:])
        messages.append({"role": "user", "content": message})

        use_provider = provider or self._active_provider
        use_model = model or self._active_model

        if use_provider == "none":
            yield "No AI provider configured. Add your ANTHROPIC_API_KEY to the .env file and restart the backend."
            return

        log.info(f"Chat → provider={use_provider}, model={use_model}")

        got_response = False
        async for chunk in self._stream_from_provider(use_provider, use_model, messages, temperature):
            got_response = True
            yield chunk

        if got_response:
            asyncio.create_task(
                self.memory.store_interaction(message, conversation_history)
            )

    async def _stream_from_provider(
        self,
        provider: str,
        model: str,
        messages: list[dict],
        temperature: float,
    ) -> AsyncIterator[str]:
        if provider == "anthropic":
            async for chunk in self._stream_anthropic(model, messages, temperature):
                yield chunk
        elif provider == "groq":
            async for chunk in self._stream_groq(model, messages, temperature):
                yield chunk
        elif provider == "openai":
            async for chunk in self._stream_openai(model, messages, temperature):
                yield chunk
        elif provider == "ollama":
            async for chunk in self._stream_ollama(model, messages, temperature):
                yield chunk
        else:
            yield "Unknown provider. Check your configuration."

    async def _stream_anthropic(self, model: str, messages: list[dict], temperature: float) -> AsyncIterator[str]:
        if not self.settings.anthropic_api_key:
            yield "Anthropic API key not set. Add ANTHROPIC_API_KEY to your .env file."
            return
        try:
            import anthropic
            system = next((m["content"] for m in messages if m["role"] == "system"), "")
            msgs = [m for m in messages if m["role"] != "system"]
            client = anthropic.AsyncAnthropic(api_key=self.settings.anthropic_api_key)
            async with client.messages.stream(
                model=model,
                max_tokens=4096,
                system=system,
                messages=msgs,
                temperature=temperature,
            ) as stream:
                async for text in stream.text_stream:
                    yield text
        except Exception as e:
            log.error(f"Anthropic stream error: {e}")
            yield f"Claude encountered an error: {e}"

    async def _stream_groq(self, model: str, messages: list[dict], temperature: float) -> AsyncIterator[str]:
        if not self.settings.groq_api_key:
            yield "Groq API key not set. Add GROQ_API_KEY to your .env file."
            return
        try:
            from groq import AsyncGroq
            client = AsyncGroq(api_key=self.settings.groq_api_key)
            stream = await client.chat.completions.create(
                model=model,
                messages=messages,
                temperature=temperature,
                stream=True,
                max_tokens=4096,
            )
            async for chunk in stream:
                if delta := chunk.choices[0].delta.content:
                    yield delta
        except Exception as e:
            log.error(f"Groq stream error: {e}")
            yield f"Groq error: {e}"

    async def _stream_openai(self, model: str, messages: list[dict], temperature: float) -> AsyncIterator[str]:
        if not self.settings.openai_api_key:
            yield "OpenAI API key not set. Add OPENAI_API_KEY to your .env file."
            return
        try:
            from openai import AsyncOpenAI
            client = AsyncOpenAI(api_key=self.settings.openai_api_key)
            async with client.chat.completions.stream(
                model=model,
                messages=messages,
                temperature=temperature,
                max_tokens=4096,
            ) as stream:
                async for text in stream.text_stream:
                    yield text
        except Exception as e:
            log.error(f"OpenAI stream error: {e}")
            yield f"OpenAI error: {e}"

    async def _stream_ollama(self, model: str, messages: list[dict], temperature: float) -> AsyncIterator[str]:
        import json
        try:
            payload = {
                "model": model,
                "messages": messages,
                "stream": True,
                "options": {"temperature": temperature},
            }
            async with self._client.stream(
                "POST",
                f"{self.settings.ollama_host}/api/chat",
                json=payload,
                timeout=self.settings.ollama_timeout,
            ) as resp:
                async for line in resp.aiter_lines():
                    if line.strip():
                        try:
                            data = json.loads(line)
                            if content := data.get("message", {}).get("content", ""):
                                yield content
                            if data.get("done"):
                                break
                        except json.JSONDecodeError:
                            pass
        except Exception as e:
            log.error(f"Ollama stream error: {e}")
            yield f"Ollama error: {e}"

    async def get_status(self) -> dict:
        memory_count = await self.memory.count()
        return {
            "status": "ok",
            "version": self.settings.app_version,
            "provider": self._active_provider,
            "model": self._active_model,
            "ollama": self._ollama_available,
            "memory_count": memory_count,
            "providers_configured": {
                "anthropic": bool(self.settings.anthropic_api_key),
                "groq": bool(self.settings.groq_api_key),
                "openai": bool(self.settings.openai_api_key),
            },
        }
