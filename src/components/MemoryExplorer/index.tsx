import { motion } from "framer-motion";
import { Brain, Clock, Tag, Trash2 } from "lucide-react";
import { useEffect, useState } from "react";
import { api } from "@/lib/api";
import type { MemoryEntry } from "@/types";

export default function MemoryExplorer() {
  const [memories, setMemories] = useState<MemoryEntry[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");

  useEffect(() => {
    api
      .get<{ memories: MemoryEntry[] }>("/memory/list")
      .then((data) => setMemories(data.memories ?? []))
      .catch(() => setMemories([]))
      .finally(() => setLoading(false));
  }, []);

  const filtered = memories.filter(
    (m) =>
      m.content.toLowerCase().includes(search.toLowerCase()) ||
      m.tags.some((t) => t.toLowerCase().includes(search.toLowerCase()))
  );

  return (
    <div className="h-full flex flex-col p-6 overflow-hidden">
      <div className="mb-5">
        <h2
          className="text-xl font-display font-bold"
          style={{ color: "rgba(240,240,255,0.9)" }}
        >
          Memory Explorer
        </h2>
        <p className="text-sm font-mono mt-1" style={{ color: "rgba(240,240,255,0.3)" }}>
          {memories.length} memories stored. Zabian never forgets.
        </p>
      </div>

      <input
        value={search}
        onChange={(e) => setSearch(e.target.value)}
        placeholder="Search memories..."
        className="zabian-input px-4 py-2.5 text-sm mb-4 w-full"
      />

      <div className="flex-1 overflow-y-auto flex flex-col gap-3 pr-1">
        {loading ? (
          Array.from({ length: 4 }).map((_, i) => (
            <div key={i} className="h-20 rounded-2xl shimmer" />
          ))
        ) : filtered.length === 0 ? (
          <div className="flex flex-col items-center justify-center h-full gap-3 opacity-40">
            <Brain size={32} style={{ color: "#9D4EDD" }} />
            <span className="font-mono text-sm" style={{ color: "rgba(240,240,255,0.5)" }}>
              No memories found.
            </span>
          </div>
        ) : (
          filtered.map((mem) => (
            <motion.div
              key={mem.id}
              initial={{ opacity: 0, y: 8 }}
              animate={{ opacity: 1, y: 0 }}
              className="p-4 rounded-2xl group relative"
              style={{
                background: "rgba(255,255,255,0.03)",
                border: "1px solid rgba(255,255,255,0.07)",
              }}
              whileHover={{
                borderColor: "rgba(157,78,221,0.25)",
                background: "rgba(157,78,221,0.04)",
              }}
            >
              <p
                className="text-sm leading-relaxed line-clamp-2 mb-3"
                style={{ color: "rgba(240,240,255,0.75)" }}
              >
                {mem.summary || mem.content}
              </p>
              <div className="flex items-center gap-3">
                <div
                  className="flex items-center gap-1"
                  style={{ color: "rgba(240,240,255,0.25)" }}
                >
                  <Clock size={11} />
                  <span className="text-xs font-mono">
                    {new Date(mem.timestamp * 1000).toLocaleDateString()}
                  </span>
                </div>
                {mem.tags.length > 0 && (
                  <div className="flex items-center gap-1 flex-wrap">
                    <Tag size={11} style={{ color: "rgba(157,78,221,0.5)" }} />
                    {mem.tags.slice(0, 3).map((tag) => (
                      <span
                        key={tag}
                        className="text-xs font-mono px-1.5 py-0.5 rounded-md"
                        style={{
                          background: "rgba(157,78,221,0.1)",
                          color: "rgba(157,78,221,0.8)",
                          border: "1px solid rgba(157,78,221,0.15)",
                        }}
                      >
                        {tag}
                      </span>
                    ))}
                  </div>
                )}
                <div
                  className="ml-auto text-xs font-mono"
                  style={{ color: "rgba(0,240,255,0.4)" }}
                >
                  #{(mem.importance * 100).toFixed(0)}
                </div>
              </div>
            </motion.div>
          ))
        )}
      </div>
    </div>
  );
}
