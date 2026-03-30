import { motion, AnimatePresence } from "framer-motion";
import { useZabianStore } from "@/store";

const MODE_LABELS: Record<string, string> = {
  idle: "Standing by",
  listening: "Listening...",
  thinking: "Processing...",
  speaking: "Speaking...",
  error: "Error",
};

const MODE_COLORS: Record<string, string> = {
  idle: "rgba(240,240,255,0.3)",
  listening: "#00F0FF",
  thinking: "#C77DFF",
  speaking: "#9D4EDD",
  error: "#FF4466",
};

export default function StatusBar() {
  const {
    orbMode,
    backendStatus,
    currentTranscript,
    activeAgents,
    setSidebarOpen,
    sidebarOpen,
  } = useZabianStore();

  const runningAgent = activeAgents.find((a) => a.status === "running");

  return (
    <div
      className="flex items-center justify-between px-4 py-1.5 flex-shrink-0"
      style={{
        height: 28,
        background: "rgba(5,5,10,0.9)",
        borderTop: "1px solid rgba(255,255,255,0.05)",
        backdropFilter: "blur(10px)",
      }}
    >
      {/* Left */}
      <div className="flex items-center gap-3">
        {!sidebarOpen && (
          <button
            onClick={() => setSidebarOpen(true)}
            className="text-xs font-mono transition-colors"
            style={{ color: "rgba(240,240,255,0.3)" }}
            onMouseEnter={(e) =>
              ((e.currentTarget as HTMLElement).style.color = "rgba(240,240,255,0.7)")
            }
            onMouseLeave={(e) =>
              ((e.currentTarget as HTMLElement).style.color = "rgba(240,240,255,0.3)")
            }
          >
            ≡ ZABIAN
          </button>
        )}
        <div className="flex items-center gap-1.5">
          <motion.div
            className="w-1.5 h-1.5 rounded-full"
            style={{ background: MODE_COLORS[orbMode] }}
            animate={
              orbMode !== "idle"
                ? { opacity: [1, 0.4, 1] }
                : { opacity: 0.6 }
            }
            transition={{ duration: 1, repeat: Infinity }}
          />
          <span
            className="text-xs font-mono"
            style={{ color: MODE_COLORS[orbMode] }}
          >
            {MODE_LABELS[orbMode]}
          </span>
        </div>

        <AnimatePresence>
          {currentTranscript && (
            <motion.span
              initial={{ opacity: 0, x: -8 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0 }}
              className="text-xs font-mono truncate max-w-xs"
              style={{ color: "rgba(240,240,255,0.5)" }}
            >
              "{currentTranscript}"
            </motion.span>
          )}
        </AnimatePresence>

        <AnimatePresence>
          {runningAgent && (
            <motion.span
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              className="text-xs font-mono"
              style={{ color: "#9D4EDD" }}
            >
              [{runningAgent.agent}] {runningAgent.action}
            </motion.span>
          )}
        </AnimatePresence>
      </div>

      {/* Right */}
      <div className="flex items-center gap-3">
        <span
          className="text-xs font-mono"
          style={{
            color: backendStatus.ollama_running
              ? "rgba(0,240,255,0.5)"
              : "rgba(255,68,102,0.5)",
          }}
        >
          {backendStatus.ollama_running ? "● Ollama" : "○ Ollama"}
        </span>
        <span className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.2)" }}>
          v{backendStatus.version}
        </span>
      </div>
    </div>
  );
}
