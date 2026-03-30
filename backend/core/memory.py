import logging
import json
import time
import hashlib
from pathlib import Path
from typing import Optional
import asyncio

log = logging.getLogger("zabian.memory")


class MemoryEngine:
    """
    Long-term memory system using ChromaDB for semantic retrieval
    and SQLite for structured metadata. RAG-powered recall.
    """

    def __init__(self, settings):
        self.settings = settings
        self._collection = None
        self._db_path = settings.data_dir / "memory.json"

    async def initialize(self):
        try:
            import chromadb
            from chromadb.config import Settings as ChromaSettings

            client = chromadb.PersistentClient(
                path=str(self.settings.chroma_persist_dir),
                settings=ChromaSettings(anonymized_telemetry=False),
            )
            self._collection = client.get_or_create_collection(
                name="zabian_memory",
                metadata={"hnsw:space": "cosine"},
            )
            log.info(f"Memory engine ready — {self._collection.count()} memories loaded.")
        except ImportError:
            log.warning("ChromaDB not installed. Memory running in JSON fallback mode.")
            self._collection = None
        except Exception as e:
            log.error(f"ChromaDB init error: {e}. Using JSON fallback.")
            self._collection = None

    async def shutdown(self):
        pass

    async def search(self, query: str, top_k: int = 5) -> list[dict]:
        if not query.strip():
            return []

        if self._collection is not None:
            try:
                results = self._collection.query(
                    query_texts=[query],
                    n_results=min(top_k, max(1, self._collection.count())),
                    include=["documents", "metadatas", "distances"],
                )
                memories = []
                docs = results.get("documents", [[]])[0]
                metas = results.get("metadatas", [[]])[0]
                dists = results.get("distances", [[]])[0]
                for doc, meta, dist in zip(docs, metas, dists):
                    memories.append({
                        "content": doc,
                        "summary": meta.get("summary", doc[:100]),
                        "timestamp": meta.get("timestamp", time.time()),
                        "tags": json.loads(meta.get("tags", "[]")),
                        "importance": 1.0 - float(dist),
                    })
                return memories
            except Exception as e:
                log.error(f"Memory search error: {e}")

        # JSON fallback
        return await self._json_search(query, top_k)

    async def _json_search(self, query: str, top_k: int) -> list[dict]:
        memories = await self._load_json_memories()
        q_lower = query.lower()
        scored = []
        for m in memories:
            score = sum(1 for word in q_lower.split() if word in m["content"].lower())
            scored.append((score, m))
        scored.sort(key=lambda x: -x[0])
        return [m for _, m in scored[:top_k]]

    async def store_interaction(self, user_message: str, history: list[dict]):
        """Summarize and store an interaction in long-term memory."""
        summary = self._quick_summarize(user_message, history)
        tags = self._extract_tags(user_message)
        importance = self._score_importance(user_message)

        entry_id = hashlib.md5(f"{user_message}{time.time()}".encode()).hexdigest()

        if self._collection is not None:
            try:
                self._collection.add(
                    ids=[entry_id],
                    documents=[user_message],
                    metadatas=[{
                        "summary": summary,
                        "timestamp": time.time(),
                        "tags": json.dumps(tags),
                        "importance": importance,
                    }],
                )
                return
            except Exception as e:
                log.error(f"Memory store error: {e}")

        # JSON fallback
        memories = await self._load_json_memories()
        memories.append({
            "id": entry_id,
            "content": user_message,
            "summary": summary,
            "timestamp": time.time(),
            "tags": tags,
            "importance": importance,
        })
        memories = memories[-500:]  # keep last 500
        await self._save_json_memories(memories)

    def _quick_summarize(self, message: str, history: list[dict]) -> str:
        return message[:200] + ("..." if len(message) > 200 else "")

    def _extract_tags(self, text: str) -> list[str]:
        keywords = []
        tag_map = {
            "code": ["code", "function", "bug", "error", "python", "javascript"],
            "task": ["task", "todo", "reminder", "do", "complete"],
            "info": ["tell me", "what is", "explain", "how does"],
            "personal": ["i am", "my name", "i feel", "i want", "i need"],
            "creative": ["write", "poem", "story", "imagine", "create"],
        }
        text_lower = text.lower()
        for tag, signals in tag_map.items():
            if any(s in text_lower for s in signals):
                keywords.append(tag)
        return keywords[:3]

    def _score_importance(self, text: str) -> float:
        score = 0.5
        high_importance = ["remember", "important", "never forget", "my name is", "i am", "birthday"]
        if any(h in text.lower() for h in high_importance):
            score += 0.3
        if len(text) > 200:
            score += 0.1
        return min(1.0, score)

    async def count(self) -> int:
        if self._collection is not None:
            try:
                return self._collection.count()
            except Exception:
                pass
        memories = await self._load_json_memories()
        return len(memories)

    async def list_memories(self, limit: int = 50) -> list[dict]:
        if self._collection is not None:
            try:
                result = self._collection.get(
                    limit=limit,
                    include=["documents", "metadatas"],
                )
                memories = []
                for doc, meta, mid in zip(
                    result.get("documents", []),
                    result.get("metadatas", []),
                    result.get("ids", []),
                ):
                    memories.append({
                        "id": mid,
                        "content": doc,
                        "summary": meta.get("summary", doc[:100]),
                        "timestamp": meta.get("timestamp", 0),
                        "tags": json.loads(meta.get("tags", "[]")),
                        "importance": meta.get("importance", 0.5),
                    })
                return memories
            except Exception as e:
                log.error(f"List memories error: {e}")

        return (await self._load_json_memories())[-limit:]

    async def _load_json_memories(self) -> list[dict]:
        if self._db_path.exists():
            try:
                return json.loads(self._db_path.read_text())
            except Exception:
                pass
        return []

    async def _save_json_memories(self, memories: list[dict]):
        self._db_path.write_text(json.dumps(memories, indent=2))
