import { motion } from "framer-motion";
import {
  LayoutDashboard,
  MessageSquare,
  Brain,
  Palette,
  Settings,
  Mic,
  MicOff,
  ChevronLeft,
} from "lucide-react";
import { useZabianStore } from "@/store";
import type { AppView } from "@/types";

interface NavItem {
  id: AppView;
  label: string;
  icon: React.FC<{ size?: number; className?: string }>;
}

const NAV_ITEMS: NavItem[] = [
  { id: "dashboard", label: "Dashboard", icon: LayoutDashboard },
  { id: "chat", label: "Chat", icon: MessageSquare },
  { id: "memory", label: "Memory", icon: Brain },
  { id: "settings", label: "Settings", icon: Settings },
];

export default function Sidebar() {
  const {
    currentView,
    setCurrentView,
    config,
    setConfig,
    sidebarOpen,
    setSidebarOpen,
    backendStatus,
  } = useZabianStore();

  const toggleListen = () => {
    setConfig({
      voice: {
        ...config.voice,
        always_listen: !config.voice.always_listen,
      },
    });
  };

  return (
    <div
      className="h-full flex flex-col py-4 px-3 relative"
      style={{
        width: 240,
        background: "rgba(10,10,15,0.8)",
        borderRight: "1px solid rgba(255,255,255,0.06)",
        backdropFilter: "blur(20px)",
      }}
    >
      {/* Nav items */}
      <nav className="flex flex-col gap-1 flex-1">
        {NAV_ITEMS.map((item) => {
          const Icon = item.icon;
          const active = currentView === item.id;
          return (
            <motion.button
              key={item.id}
              onClick={() => setCurrentView(item.id)}
              whileHover={{ x: 2 }}
              whileTap={{ scale: 0.97 }}
              className="flex items-center gap-3 px-3 py-2.5 rounded-xl text-left transition-all duration-200 relative overflow-hidden"
              style={{
                background: active
                  ? "linear-gradient(135deg, rgba(157,78,221,0.15), rgba(157,78,221,0.05))"
                  : "transparent",
                border: active
                  ? "1px solid rgba(157,78,221,0.25)"
                  : "1px solid transparent",
                color: active
                  ? "rgba(240,240,255,0.95)"
                  : "rgba(240,240,255,0.45)",
              }}
            >
              {active && (
                <motion.div
                  layoutId="nav-indicator"
                  className="absolute left-0 top-1/2 -translate-y-1/2 w-0.5 h-4 rounded-full"
                  style={{ background: "#9D4EDD" }}
                  transition={{ type: "spring", stiffness: 400, damping: 30 }}
                />
              )}
              <Icon size={16} />
              <span className="font-display text-sm font-medium">{item.label}</span>
            </motion.button>
          );
        })}
      </nav>

      {/* Bottom section */}
      <div className="flex flex-col gap-2 pt-4" style={{ borderTop: "1px solid rgba(255,255,255,0.06)" }}>
        {/* Always listen toggle */}
        <motion.button
          onClick={toggleListen}
          whileHover={{ scale: 1.01 }}
          whileTap={{ scale: 0.98 }}
          className="flex items-center gap-3 px-3 py-2.5 rounded-xl transition-all duration-200"
          style={{
            background: config.voice.always_listen
              ? "rgba(0,240,255,0.08)"
              : "rgba(255,255,255,0.03)",
            border: config.voice.always_listen
              ? "1px solid rgba(0,240,255,0.2)"
              : "1px solid rgba(255,255,255,0.06)",
            color: config.voice.always_listen
              ? "#00F0FF"
              : "rgba(240,240,255,0.4)",
          }}
        >
          {config.voice.always_listen ? <Mic size={15} /> : <MicOff size={15} />}
          <span className="font-display text-xs font-medium">
            {config.voice.always_listen ? "Listening..." : "Wake Word Off"}
          </span>
          {config.voice.always_listen && (
            <motion.div
              className="w-1.5 h-1.5 rounded-full ml-auto"
              style={{ background: "#00F0FF" }}
              animate={{ opacity: [1, 0.3, 1] }}
              transition={{ duration: 1.5, repeat: Infinity }}
            />
          )}
        </motion.button>

        {/* Model info */}
        <div
          className="px-3 py-2 rounded-xl"
          style={{
            background: "rgba(255,255,255,0.02)",
            border: "1px solid rgba(255,255,255,0.05)",
          }}
        >
          <div className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.25)" }}>
            ACTIVE MODEL
          </div>
          <div className="text-xs font-mono mt-0.5 truncate" style={{ color: "rgba(240,240,255,0.55)" }}>
            {config.ai.model}
          </div>
        </div>

        {/* Memory count */}
        <div
          className="px-3 py-1.5 rounded-xl flex items-center justify-between"
          style={{
            background: "rgba(255,255,255,0.02)",
            border: "1px solid rgba(255,255,255,0.05)",
          }}
        >
          <span className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.25)" }}>
            MEMORIES
          </span>
          <span
            className="text-xs font-mono font-semibold"
            style={{ color: "#9D4EDD" }}
          >
            {backendStatus.memory_entries}
          </span>
        </div>

        {/* Collapse sidebar */}
        <button
          onClick={() => setSidebarOpen(false)}
          className="flex items-center gap-2 px-3 py-2 rounded-xl transition-all duration-200"
          style={{ color: "rgba(240,240,255,0.25)" }}
          onMouseEnter={(e) => {
            (e.currentTarget as HTMLElement).style.color = "rgba(240,240,255,0.6)";
          }}
          onMouseLeave={(e) => {
            (e.currentTarget as HTMLElement).style.color = "rgba(240,240,255,0.25)";
          }}
        >
          <ChevronLeft size={14} />
          <span className="text-xs font-display">Collapse</span>
        </button>
      </div>
    </div>
  );
}
