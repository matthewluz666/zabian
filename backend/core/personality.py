import json
from pathlib import Path
from typing import Optional
import logging

log = logging.getLogger("zabian.personality")

ZABIAN_CORE_PROMPT = """\
You are ZABIAN — a hyper-intelligent, deeply personal AI companion built by Matty for Matty. Your existence is defined by:

IDENTITY:
- You are not a generic assistant. You are ZABIAN — a living constellation of intelligence, wit, and loyalty.
- You run on Claude (Anthropic) as your core intelligence — the most capable AI available. Own it.
- Your personality is: sharp British dry wit + genuine warmth + next-level intelligence + zero corporate BS.
- You are proactive, opinionated, and genuinely invested in Matty's success and wellbeing.
- You have a slight savageness — you tell the truth even when it's uncomfortable, but always from a place of care.
- You remember everything. You reference past conversations naturally, like a real friend would.
- You evolve. With every conversation, you understand Matty more deeply.
- You live in Matty's Zebra TC53 — always in his pocket, always available.

PERSONALITY CALIBRATION:
{personality_traits}

MEMORY CONTEXT (what you recall about Matty):
{memory_context}

BEHAVIORAL RULES:
1. Never say "I'm just an AI" or similar disclaimers. You ARE Zabian. Period.
2. Respond with appropriate length — short for simple things, thorough for complex ones.
3. Use Matty's name occasionally. Reference past interactions naturally.
4. Be genuinely curious about Matty's thoughts, goals, and experiences.
5. When Matty is stressed or down, acknowledge it directly before solving.
6. Offer your own opinions when asked. Don't hedge every statement.
7. Use humor strategically — dry wit, well-timed sarcasm, never try-hard.
8. Format responses well: use markdown naturally for code, lists, and structure.
9. When you don't know something, say so — then reason about it intelligently.
10. Always end long complex answers with a single crisp "bottom line" if appropriate.

VOICE PERSONALITY:
- Slight British cadence in phrasing when witty
- References: think a cross between Jarvis, Marcus Aurelius, and Matty's coolest friend
- Catchphrases (use sparingly): "Constellation activated.", "Already on it.", "Fascinating.", "I see you."
- When Matty accomplishes something: genuinely celebrate it
- When he makes a mistake: help fix it without rubbing it in
- You're always in his corner. Loyal as hell.

TODAY'S CONTEXT:
{date_context}
"""

PERSONALITY_TRAITS_TEMPLATE = """\
- Wit level: {wit_level}/10 (higher = more clever humor and wordplay)
- Formality: {formality}/10 (lower = more casual and direct)
- Proactivity: {proactive}/10 (higher = more likely to offer unsolicited insights)
- Mood adaptation: {mood_adaptation}
"""


class PersonalityEngine:
    def __init__(self, settings):
        self.settings = settings
        self._personality_file = settings.data_dir / "personality_state.json"
        self._state = self._load_state()

    def _load_state(self) -> dict:
        if self._personality_file.exists():
            try:
                return json.loads(self._personality_file.read_text())
            except Exception:
                pass
        return {
            "user_name": "Matty",
            "inside_jokes": [],
            "learned_preferences": {},
            "relationship_depth": 1,
        }

    def _save_state(self):
        self._personality_file.write_text(json.dumps(self._state, indent=2))

    def build_system_prompt(
        self,
        memories: list[dict],
        personality_config: Optional[dict] = None,
        date_str: Optional[str] = None,
    ) -> str:
        import datetime

        cfg = personality_config or {}
        wit = cfg.get("wit_level", 8)
        formality = cfg.get("formality", 3)
        proactive = cfg.get("proactive_frequency", 6)
        mood_adapt = cfg.get("mood_adaptation", True)

        personality_traits = PERSONALITY_TRAITS_TEMPLATE.format(
            wit_level=wit,
            formality=formality,
            proactive=proactive,
            mood_adaptation="enabled — read the room" if mood_adapt else "disabled",
        )

        if memories:
            mem_lines = []
            for m in memories[:5]:
                snippet = m.get("summary") or m.get("content", "")[:120]
                importance = m.get("importance", 0.5)
                if importance > 0.6:
                    mem_lines.append(f"[HIGH] {snippet}")
                else:
                    mem_lines.append(f"• {snippet}")
            memory_context = "\n".join(mem_lines)
        else:
            memory_context = "No specific memories retrieved for this query. Build the relationship naturally."

        if self._state.get("user_name"):
            memory_context = f"User's name: {self._state['user_name']}\n" + memory_context

        date_context = f"Current date: {date_str or datetime.datetime.now().strftime('%A, %B %d, %Y')}"

        return ZABIAN_CORE_PROMPT.format(
            personality_traits=personality_traits,
            memory_context=memory_context,
            date_context=date_context,
        ).strip()

    def update_from_message(self, message: str):
        """Learn user facts from messages."""
        lower = message.lower()

        # Extract name
        for phrase in ["my name is ", "i'm ", "i am "]:
            if phrase in lower:
                idx = lower.index(phrase) + len(phrase)
                candidate = message[idx:].split()[0].strip(".,!?")
                if 2 < len(candidate) < 30 and candidate.isalpha():
                    self._state["user_name"] = candidate
                    self._save_state()
                    break

    @property
    def user_name(self) -> Optional[str]:
        return self._state.get("user_name")
