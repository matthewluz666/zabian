import logging
import re
from typing import TYPE_CHECKING, Optional, AsyncIterator, Callable

if TYPE_CHECKING:
    from agents.guardian_agent import GuardianAgent

log = logging.getLogger("zabian.agents")


class AgentOrchestrator:
    """
    Multi-agent orchestrator. Routes queries to specialized agents.
    Streams results token-by-token.
    """

    AGENT_DESCRIPTIONS = {
        "planner": "Breaking down complex tasks, plans, to-dos, structured workflows",
        "researcher": "Searching, fact-finding, current events, knowledge retrieval",
        "executor": "Code writing, debugging, technical implementation",
        "creative": "Writing, storytelling, brainstorming, creative tasks",
        "analyst": "Data analysis, math, reasoning, pattern recognition",
        "joker": "Casual banter, jokes, entertainment",
        "android": "Phone control, Android device, apps, SMS, calls, settings",
    }

    ROUTING_PATTERNS = {
        "android": [
            # Device / app control
            "my phone", "my android", "open on my phone", "launch on my phone",
            "open spotify", "open youtube", "open instagram", "open whatsapp",
            "open telegram", "open discord", "open netflix", "open tiktok",
            "open chrome", "open maps", "open camera", "open settings",
            "kill app", "close app", "force stop", "close spotify", "close instagram",
            "take a screenshot", "screenshot my phone", "screen on", "screen off",
            "turn off screen", "turn on screen", "lock screen", "unlock screen",
            # Volume / media
            "volume up", "volume down", "mute my phone", "turn up volume",
            "turn down volume", "louder", "quieter", "play music", "pause music",
            "next song", "previous song", "skip track", "what's playing", "now playing",
            # Notifications / SMS
            "my notifications", "read my notifications", "clear notifications",
            "read my texts", "read my sms", "latest texts", "latest messages",
            "send a text", "text ", "send sms", "send message to ",
            # Calls
            "call ", "phone call", "ring ", "dial ", "answer call", "hang up", "end call",
            # Settings
            "turn on wifi", "turn off wifi", "enable wifi", "disable wifi",
            "turn on bluetooth", "turn off bluetooth", "airplane mode",
            "do not disturb", "dnd", "brightness", "auto rotate",
            "mobile data on", "mobile data off",
            # System
            "battery", "battery level", "how much battery", "phone battery",
            "phone status", "reboot phone", "restart phone", "shutdown phone",
            "wifi adb", "connect phone wirelessly",
            # Files
            "files on my phone", "push file", "pull file",
        ],
        "researcher": [
            "search", "find", "look up", "what is", "who is", "when did", "latest",
            "news", "current", "today", "recent", "discover",
        ],
        "executor": [
            "code", "write a function", "debug", "fix this", "implement", "script",
            "python", "javascript", "typescript", "rust", "sql", "bash",
        ],
        "planner": [
            "plan", "schedule", "organize", "steps to", "roadmap",
            "strategy", "break down", "todo", "goals",
        ],
        "creative": [
            "write", "story", "poem", "create", "imagine", "design",
            "brainstorm", "come up with", "invent",
        ],
        "analyst": [
            "analyze", "calculate", "math", "statistics", "compare",
            "reason", "logic", "data", "pattern",
        ],
        "joker": ["joke", "funny", "banter", "roast", "entertain", "laugh"],
    }

    # Map NLP phrases → Android intent + params extractor
    ANDROID_INTENT_MAP: list[tuple[list[str], str, dict]] = [
        # Apps — launch
        (["open ", "launch ", "start "], "launch_app", {}),
        (["close ", "kill ", "force stop "], "kill_app", {}),
        # Screen
        (["screenshot", "take a photo of screen"], "screenshot", {}),
        (["screen off", "turn off screen", "lock screen", "turn screen off"], "screen_off", {}),
        (["screen on", "turn on screen", "wake up", "turn screen on"], "screen_on", {}),
        # Volume
        (["volume up", "louder", "increase volume", "turn up"], "volume_up", {"steps": 2}),
        (["volume down", "quieter", "decrease volume", "turn down"], "volume_down", {"steps": 2}),
        (["mute"], "mute", {}),
        # Media
        (["play", "resume music", "unpause"], "media_play_pause", {}),
        (["pause music", "pause song"], "media_play_pause", {}),
        (["next song", "next track", "skip"], "media_next", {}),
        (["previous song", "prev track", "go back"], "media_previous", {}),
        (["stop music", "stop media"], "media_stop", {}),
        (["what's playing", "now playing", "what song"], "now_playing", {}),
        # Battery
        (["battery", "how much charge"], "get_battery", {}),
        # Status
        (["phone status", "device status", "phone info"], "get_status", {}),
        # Notifications
        (["notifications", "read notifications", "show notifications"], "get_notifications", {}),
        (["clear notifications"], "clear_notifications", {}),
        # SMS
        (["read my texts", "read sms", "latest texts", "show messages"], "get_sms", {"count": 5}),
        (["send a text", "send sms", "text "], "send_sms", {}),
        # Calls
        (["call ", "phone call", "dial ", "ring "], "make_call", {}),
        (["end call", "hang up", "stop call"], "end_call", {}),
        (["answer"], "answer_call", {}),
        # Wifi
        (["wifi on", "turn on wifi", "enable wifi"], "wifi_on", {}),
        (["wifi off", "turn off wifi", "disable wifi"], "wifi_off", {}),
        # Bluetooth
        (["bluetooth on", "enable bluetooth", "turn on bluetooth"], "bluetooth_on", {}),
        (["bluetooth off", "disable bluetooth", "turn off bluetooth"], "bluetooth_off", {}),
        # Airplane mode
        (["airplane mode on", "enable airplane"], "airplane_on", {}),
        (["airplane mode off", "disable airplane"], "airplane_off", {}),
        # DND
        (["do not disturb on", "dnd on", "enable dnd"], "dnd_on", {}),
        (["do not disturb off", "dnd off", "disable dnd"], "dnd_off", {}),
        # Settings
        (["brightness"], "brightness", {}),
        (["wifi adb", "wireless adb", "connect wirelessly"], "wifi_adb", {}),
        # Reboot
        (["reboot", "restart phone", "reboot phone"], "reboot", {}),
        (["shutdown phone", "turn off phone"], "shutdown", {}),
    ]

    def __init__(self, zabian_core):
        self.core = zabian_core
        self._android: Optional["AndroidAgent"] = None  # type: ignore

    async def get_android(self):
        """Lazy-initialize Android agent."""
        if self._android is None:
            from agents.android_agent import AndroidAgent
            self._android = AndroidAgent()
            ok = await self._android.initialize()
            if not ok:
                log.warning("Android agent initialized but ADB not available.")
        return self._android

    def route_message(self, message: str) -> str:
        lower = message.lower()
        scores: dict[str, int] = {k: 0 for k in self.ROUTING_PATTERNS}
        for agent, patterns in self.ROUTING_PATTERNS.items():
            for pattern in patterns:
                if pattern in lower:
                    scores[agent] += (3 if agent == "android" else 1)

        high = [(a, s) for a, s in scores.items() if s > 0]
        if len(high) >= 3 and "android" not in [a for a, _ in high]:
            return "multi"
        if high:
            return max(high, key=lambda x: x[1])[0]
        return "zabian"

    def parse_android_intent(self, message: str) -> tuple[str, dict]:
        """Extract Android intent and parameters from natural language."""
        lower = message.lower().strip()

        for triggers, intent, base_params in self.ANDROID_INTENT_MAP:
            for trigger in triggers:
                if trigger in lower:
                    params = dict(base_params)

                    # Extract app name for launch/kill
                    if intent in ("launch_app", "kill_app"):
                        after = lower.split(trigger, 1)[-1].strip()
                        after = re.sub(r"\b(on my phone|on my android|please|app)\b", "", after).strip()
                        params["app"] = after or "settings"

                    # Extract brightness level
                    if intent == "brightness":
                        m = re.search(r"(\d+)\s*%?", lower)
                        if m:
                            pct = int(m.group(1))
                            params["level"] = int(pct / 100 * 255)
                        else:
                            params["level"] = 128

                    # Extract SMS params
                    if intent == "send_sms":
                        # "send a text to John saying I'll be late"
                        to_m = re.search(r"(?:to|for)\s+([\w\s]+?)(?:\s+saying|\s+that|\s+message|\s*:)", lower)
                        msg_m = re.search(r"(?:saying|that|message:?)\s+(.+)$", lower)
                        num_m = re.search(r"(\+?[\d\s\-]{7,15})", message)
                        if to_m:
                            params["name"] = to_m.group(1).strip()
                        if num_m:
                            params["number"] = num_m.group(1).replace(" ", "").replace("-", "")
                        if msg_m:
                            params["message"] = msg_m.group(1).strip()

                    # Extract call params
                    if intent == "make_call":
                        after = lower.split(trigger, 1)[-1].strip()
                        after = re.sub(r"\b(please|on my phone)\b", "", after).strip()
                        num_m = re.search(r"(\+?[\d\s\-]{7,15})", message)
                        if num_m:
                            params["number"] = num_m.group(1).replace(" ", "").replace("-", "")
                        else:
                            params["name"] = after

                    # Volume steps
                    if intent in ("volume_up", "volume_down"):
                        m = re.search(r"(\d+)\s*(?:steps?|times?|notches?)", lower)
                        if m:
                            params["steps"] = int(m.group(1))

                    return intent, params

        return "get_status", {}

    async def run(
        self,
        message: str,
        history: list[dict],
        config: dict,
        on_agent_action: Optional[Callable] = None,
        guardian: Optional["GuardianAgent"] = None,
    ) -> AsyncIterator[str]:
        use_agents = config.get("use_agents", True)

        if not use_agents:
            async for chunk in self.core.chat_stream(
                message=message,
                conversation_history=history,
                provider=config.get("provider", "ollama"),
                model=config.get("model"),
                temperature=config.get("temperature", 0.85),
                personality_config=config.get("personality"),
            ):
                yield chunk
            return

        agent = self.route_message(message)
        log.info(f"Routing → {agent}")

        if on_agent_action:
            await on_agent_action(agent, "activating", "running")

        if agent == "android":
            async for chunk in self._run_android(message, history, config, on_agent_action, guardian=guardian):
                yield chunk
        elif agent == "researcher":
            async for chunk in self._run_researcher(message, history, config, on_agent_action):
                yield chunk
        elif agent == "executor":
            async for chunk in self._run_executor(message, history, config, on_agent_action):
                yield chunk
        elif agent == "multi":
            async for chunk in self._run_multi(message, history, config, on_agent_action):
                yield chunk
        else:
            system_hint = self._get_agent_hint(agent)
            augmented = f"[{agent.upper()} MODE] {system_hint}\n\n{message}" if agent != "zabian" else message
            async for chunk in self.core.chat_stream(
                message=augmented,
                conversation_history=history,
                provider=config.get("provider", "ollama"),
                model=config.get("model"),
                temperature=config.get("temperature", 0.85),
                personality_config=config.get("personality"),
            ):
                yield chunk

        if on_agent_action:
            await on_agent_action(agent, "done", "done")

    async def _run_android(self, message, history, config, on_agent_action, guardian=None) -> AsyncIterator[str]:
        android = await self.get_android()

        if not android.adb.connected:
            await android.adb.refresh_devices()

        if not android.adb.connected:
            yield "No Android device detected. Make sure:\n1. USB debugging is enabled on your phone\n2. The phone is connected via USB\n3. You've accepted the RSA fingerprint prompt on the phone\n\nRun `adb devices` in terminal to verify."
            return

        intent, params = self.parse_android_intent(message)
        log.info(f"Android intent: {intent} | params: {params}")

        # ── Guardian permission gate ──────────────────────────────────────
        if guardian:
            if on_agent_action:
                await on_agent_action("guardian", "requesting your permission...", "running")
            approved = await guardian.request(intent, params)
            if not approved:
                yield (
                    "Permission denied — I won't take action without your explicit go-ahead. "
                    "Just say the word whenever you're ready."
                )
                return

        if on_agent_action:
            await on_agent_action("android", f"executing: {intent}", "running")

        result = await android.handle_intent(intent, params)

        # Stream the result back through Zabian's personality
        narrative_prompt = (
            f"The user asked: '{message}'\n"
            f"I executed the Android command and got this result: {result}\n\n"
            f"Acknowledge what was done in your natural Zabian voice — brief, confident, no fluff. "
            f"If it was successful, confirm it. If there was an error, explain it clearly."
        )

        async for chunk in self.core.chat_stream(
            message=narrative_prompt,
            conversation_history=history[-4:],
            provider=config.get("provider", "ollama"),
            model=config.get("model"),
            temperature=0.7,
            personality_config=config.get("personality"),
        ):
            yield chunk

    async def _run_researcher(self, message, history, config, on_agent_action) -> AsyncIterator[str]:
        web_enabled = config.get("web_search", False)
        context = ""
        if web_enabled:
            if on_agent_action:
                await on_agent_action("researcher", "searching web...", "running")
            try:
                context = await self._web_search(message)
            except Exception as e:
                log.error(f"Web search error: {e}")
        augmented = message
        if context:
            augmented = f"Fresh web research:\n{context}\n\nQuery: {message}"
        async for chunk in self.core.chat_stream(
            message=augmented,
            conversation_history=history,
            provider=config.get("provider", "ollama"),
            model=config.get("model"),
            temperature=0.7,
            personality_config=config.get("personality"),
        ):
            yield chunk

    async def _run_executor(self, message, history, config, on_agent_action) -> AsyncIterator[str]:
        if on_agent_action:
            await on_agent_action("executor", "writing code...", "running")
        prompt = (
            f"{message}\n\nProvide complete, working, well-structured code. "
            "Add brief comments only where non-obvious. Include usage example."
        )
        async for chunk in self.core.chat_stream(
            message=prompt,
            conversation_history=history,
            provider=config.get("provider", "ollama"),
            model=config.get("model"),
            temperature=0.3,
            personality_config=config.get("personality"),
        ):
            yield chunk

    async def _run_multi(self, message, history, config, on_agent_action) -> AsyncIterator[str]:
        if on_agent_action:
            await on_agent_action("orchestrator", "coordinating agents...", "running")
        prompt = (
            f"Complex multi-part request — address each part systematically:\n\n{message}"
        )
        async for chunk in self.core.chat_stream(
            message=prompt,
            conversation_history=history,
            provider=config.get("provider", "ollama"),
            model=config.get("model"),
            temperature=config.get("temperature", 0.85),
            personality_config=config.get("personality"),
        ):
            yield chunk

    def _get_agent_hint(self, agent: str) -> str:
        hints = {
            "planner": "Create a clear, structured plan with numbered steps. Be specific and actionable.",
            "creative": "Engage your full creative capacity. Be vivid, original, and genuinely creative.",
            "analyst": "Be precise, logical, and thorough. Show your reasoning.",
            "joker": "Be genuinely witty and entertaining. Match the user's energy.",
        }
        return hints.get(agent, "")

    async def _web_search(self, query: str) -> str:
        try:
            from duckduckgo_search import DDGS
            with DDGS() as ddgs:
                results = list(ddgs.text(query, max_results=4))
            if not results:
                return ""
            return "\n\n".join(
                f"**{r.get('title', '')}**\n{r.get('body', '')[:300]}"
                for r in results
            )
        except Exception as e:
            log.error(f"DDG search error: {e}")
            return ""
