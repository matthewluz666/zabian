import { motion } from "framer-motion";
import {
  Zap,
  Brain,
  MessageSquare,
  Mic,
  Clock,
  TrendingUp,
  ChevronRight,
} from "lucide-react";
import { useZabianStore } from "@/store";
import OrbCanvas from "@/components/OrbCore";
import VoiceWave from "@/components/VoiceWave";
import PhoneStatus from "@/components/PhoneStatus";
import { useVoice } from "@/hooks/useVoice";
import { useZabian } from "@/hooks/useZabian";

function StatCard({
  icon: Icon,
  label,
  value,
  accent,
}: {
  icon: React.FC<{ size?: number }>;
  label: string;
  value: string | number;
  accent: string;
}) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      whileHover={{ y: -2 }}
      className="flex items-center gap-3 p-4 rounded-2xl"
      style={{
        background: "linear-gradient(135deg, rgba(255,255,255,0.04), rgba(255,255,255,0.01))",
        border: "1px solid rgba(255,255,255,0.08)",
      }}
    >
      <div
        className="w-9 h-9 rounded-xl flex items-center justify-center flex-shrink-0"
        style={{
          background: `${accent}15`,
          border: `1px solid ${accent}25`,
          color: accent,
        }}
      >
        <Icon size={16} />
      </div>
      <div>
        <div className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.35)" }}>
          {label}
        </div>
        <div
          className="text-lg font-display font-semibold mt-0.5"
          style={{ color: "rgba(240,240,255,0.9)" }}
        >
          {value}
        </div>
      </div>
    </motion.div>
  );
}

function QuickActionButton({
  label,
  prompt,
  onSend,
}: {
  label: string;
  prompt: string;
  onSend: (p: string) => void;
}) {
  return (
    <motion.button
      whileHover={{ x: 3, background: "rgba(157,78,221,0.08)" }}
      whileTap={{ scale: 0.98 }}
      onClick={() => onSend(prompt)}
      className="flex items-center justify-between w-full px-4 py-3 rounded-xl text-left transition-all duration-200"
      style={{
        background: "rgba(255,255,255,0.02)",
        border: "1px solid rgba(255,255,255,0.06)",
        color: "rgba(240,240,255,0.65)",
      }}
    >
      <span className="text-sm font-display">{label}</span>
      <ChevronRight size={14} style={{ color: "rgba(157,78,221,0.6)" }} />
    </motion.button>
  );
}

export default function Dashboard() {
  const { messages, backendStatus, config, isListening } = useZabianStore();
  const { sendMessage } = useZabian();
  const { toggleListen } = useVoice();

  const today = new Date().toLocaleDateString("en-US", {
    weekday: "long",
    month: "long",
    day: "numeric",
  });

  const QUICK_ACTIONS = [
    { label: "Morning briefing", prompt: "Give me a morning briefing and top 3 priorities for today." },
    { label: "What should I focus on?", prompt: "Based on what you know about me, what should I focus on right now?" },
    { label: "Surprise me", prompt: "Tell me something fascinating I probably don't know." },
    { label: "Daily optimization", prompt: "How can I optimize my day? Give me 3 specific, actionable suggestions." },
  ];

  return (
    <div className="h-full flex overflow-hidden">
      {/* Left column: Orb */}
      <div
        className="flex flex-col items-center justify-center flex-shrink-0 relative"
        style={{
          width: 340,
          borderRight: "1px solid rgba(255,255,255,0.05)",
          background: "rgba(10,10,15,0.3)",
        }}
      >
        {/* Date */}
        <div
          className="absolute top-6 text-xs font-mono tracking-wider"
          style={{ color: "rgba(240,240,255,0.25)" }}
        >
          {today.toUpperCase()}
        </div>

        {/* Orb */}
        <div className="w-72 h-72 relative">
          <OrbCanvas />
        </div>

        {/* Voice wave */}
        <div
          className="w-60 h-20 mt-1"
          style={{ opacity: isListening ? 1 : 0.35 }}
        >
          <VoiceWave />
        </div>

        {/* Mic toggle */}
        <motion.button
          onClick={toggleListen}
          whileHover={{ scale: 1.03 }}
          whileTap={{ scale: 0.96 }}
          className="mt-3 flex items-center gap-2 px-5 py-2.5 rounded-full transition-all duration-300"
          style={{
            background: isListening
              ? "rgba(0,240,255,0.1)"
              : "rgba(157,78,221,0.1)",
            border: isListening
              ? "1px solid rgba(0,240,255,0.3)"
              : "1px solid rgba(157,78,221,0.25)",
            color: isListening ? "#00F0FF" : "#9D4EDD",
            boxShadow: isListening
              ? "0 0 20px rgba(0,240,255,0.2)"
              : "0 0 15px rgba(157,78,221,0.15)",
          }}
        >
          <Mic size={15} />
          <span className="text-sm font-display font-medium">
            {isListening ? "Stop Listening" : "Activate Voice"}
          </span>
        </motion.button>

        {/* Wake word hint */}
        <div
          className="mt-3 text-xs font-mono"
          style={{ color: "rgba(240,240,255,0.2)" }}
        >
          or say "{config.voice.wake_word}"
        </div>
      </div>

      {/* Right column: stats + actions */}
      <div className="flex-1 flex flex-col overflow-y-auto p-6 gap-5">
        {/* Header */}
        <div>
          <motion.h1
            initial={{ opacity: 0, y: -8 }}
            animate={{ opacity: 1, y: 0 }}
            className="text-2xl font-display font-bold"
            style={{
              background: "linear-gradient(135deg, #F0F0FF 0%, #C77DFF 100%)",
              WebkitBackgroundClip: "text",
              WebkitTextFillColor: "transparent",
            }}
          >
            Welcome back.
          </motion.h1>
          <motion.p
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            transition={{ delay: 0.1 }}
            className="text-sm font-mono mt-1"
            style={{ color: "rgba(240,240,255,0.35)" }}
          >
            Your constellation is active and watching.
          </motion.p>
        </div>

        {/* Stats grid */}
        <div className="grid grid-cols-2 gap-3">
          <StatCard
            icon={MessageSquare}
            label="CONVERSATIONS"
            value={messages.filter((m) => m.role === "user").length}
            accent="#9D4EDD"
          />
          <StatCard
            icon={Brain}
            label="MEMORIES"
            value={backendStatus.memory_entries}
            accent="#00F0FF"
          />
          <StatCard
            icon={Zap}
            label="STATUS"
            value={backendStatus.connected ? "Online" : "Offline"}
            accent={backendStatus.connected ? "#00F0FF" : "#FF4466"}
          />
          <StatCard
            icon={TrendingUp}
            label="MODEL"
            value={config.ai.model.split(":")[0]}
            accent="#C77DFF"
          />
        </div>

        {/* Quick actions */}
        <div>
          <div
            className="flex items-center gap-2 mb-3"
            style={{ color: "rgba(240,240,255,0.4)" }}
          >
            <Clock size={13} />
            <span className="text-xs font-mono tracking-wider">QUICK ACTIONS</span>
          </div>
          <div className="flex flex-col gap-2">
            {QUICK_ACTIONS.map((a) => (
              <QuickActionButton
                key={a.label}
                label={a.label}
                prompt={a.prompt}
                onSend={(p) => {
                  sendMessage(p);
                  useZabianStore.getState().setCurrentView("chat");
                }}
              />
            ))}
          </div>
        </div>

        {/* Recent message preview */}
        {messages.length > 0 && (
          <div>
            <div
              className="flex items-center gap-2 mb-3"
              style={{ color: "rgba(240,240,255,0.4)" }}
            >
              <MessageSquare size={13} />
              <span className="text-xs font-mono tracking-wider">LAST EXCHANGE</span>
            </div>
            <div
              className="p-4 rounded-2xl"
              style={{
                background: "rgba(255,255,255,0.02)",
                border: "1px solid rgba(255,255,255,0.06)",
              }}
            >
              <p
                className="text-sm font-body line-clamp-3"
                style={{ color: "rgba(240,240,255,0.55)" }}
              >
                {messages[messages.length - 1].content}
              </p>
            </div>
          </div>
        )}

        {/* Phone status widget */}
        <div>
          <div
            className="flex items-center gap-2 mb-3"
            style={{ color: "rgba(240,240,255,0.4)" }}
          >
            <Zap size={13} />
            <span className="text-xs font-mono tracking-wider">ANDROID DEVICE</span>
          </div>
          <PhoneStatus />
        </div>
      </div>
    </div>
  );
}
