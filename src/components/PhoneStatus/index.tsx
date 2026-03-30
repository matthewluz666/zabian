import { useEffect, useState, useCallback } from "react";
import { motion, AnimatePresence } from "framer-motion";
import {
  Smartphone,
  Battery,
  BatteryCharging,
  Wifi,
  MessageSquare,
  Bell,
  Volume2,
  VolumeX,
  Camera,
  Phone,
  PhoneOff,
  RefreshCw,
  Zap,
  ChevronDown,
  ChevronUp,
  Play,
  SkipForward,
  SkipBack,
  Monitor,
  Settings,
} from "lucide-react";
import { api } from "@/lib/api";

interface AndroidStatus {
  connected: boolean;
  serial?: string;
  model?: string;
  android_version?: string;
  battery?: {
    level: number;
    status: string;
    charging: boolean;
    temperature_c: number;
  };
  storage?: { total_gb: number; used_gb: number; free_gb: number; percent_used: number };
  wifi?: { ssid: string; signal: number; speed_mbps: number };
  screen_on?: boolean;
  volumes?: { music?: number; ring?: number };
}

type QuickAction = {
  icon: typeof Play;
  label: string;
  intent: string;
  params?: Record<string, unknown>;
  accent?: string;
};

const QUICK_ACTIONS: QuickAction[] = [
  { icon: Monitor, label: "Screenshot", intent: "screenshot", accent: "#00F0FF" },
  { icon: SkipBack, label: "Prev", intent: "media_previous", accent: "#9D4EDD" },
  { icon: Play, label: "Play/Pause", intent: "media_play_pause", accent: "#9D4EDD" },
  { icon: SkipForward, label: "Next", intent: "media_next", accent: "#9D4EDD" },
  { icon: Volume2, label: "Vol Up", intent: "volume_up", params: { steps: 2 }, accent: "#C77DFF" },
  { icon: VolumeX, label: "Vol Down", intent: "volume_down", params: { steps: 2 }, accent: "#C77DFF" },
  { icon: Bell, label: "Notifs", intent: "get_notifications", accent: "#00F0FF" },
  { icon: MessageSquare, label: "Texts", intent: "get_sms", params: { count: 5 }, accent: "#00F0FF" },
];

function BatteryIcon({ level, charging }: { level: number; charging: boolean }) {
  const color =
    level > 60 ? "#00F0FF" : level > 25 ? "#C77DFF" : "#FF4466";
  return (
    <div className="relative flex items-center gap-1">
      {charging ? (
        <BatteryCharging size={16} style={{ color }} />
      ) : (
        <Battery size={16} style={{ color }} />
      )}
      <span
        className="text-xs font-mono font-semibold"
        style={{ color }}
      >
        {level}%
      </span>
      {charging && (
        <motion.div
          animate={{ opacity: [0.5, 1, 0.5] }}
          transition={{ duration: 1, repeat: Infinity }}
        >
          <Zap size={9} style={{ color: "#00F0FF" }} />
        </motion.div>
      )}
    </div>
  );
}

async function runCommand(intent: string, params: Record<string, unknown> = {}) {
  return api.post<{ result: string }>("/android/command", { intent, params });
}

export default function PhoneStatus() {
  const [status, setStatus] = useState<AndroidStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [expanded, setExpanded] = useState(false);
  const [actionResult, setActionResult] = useState("");
  const [refreshing, setRefreshing] = useState(false);
  const [lastAction, setLastAction] = useState("");

  const fetchStatus = useCallback(async () => {
    try {
      const data = await api.get<AndroidStatus>("/android/status");
      setStatus(data);
    } catch {
      setStatus({ connected: false });
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchStatus();
    const interval = setInterval(fetchStatus, 15000);
    return () => clearInterval(interval);
  }, [fetchStatus]);

  const handleQuickAction = async (action: QuickAction) => {
    setLastAction(action.label);
    try {
      const res = await runCommand(action.intent, action.params ?? {});
      setActionResult(res.result);
      setTimeout(() => setActionResult(""), 4000);
      if (action.intent === "screenshot") {
        window.open("http://localhost:8000/api/android/screenshot", "_blank");
      }
    } catch {
      setActionResult("Action failed.");
      setTimeout(() => setActionResult(""), 3000);
    }
  };

  const handleRefresh = () => {
    setRefreshing(true);
    fetchStatus();
  };

  if (loading) {
    return (
      <div
        className="rounded-2xl p-4 shimmer"
        style={{
          height: 100,
          background: "rgba(255,255,255,0.02)",
          border: "1px solid rgba(255,255,255,0.06)",
        }}
      />
    );
  }

  const disconnected = !status?.connected;

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      className="rounded-2xl overflow-hidden"
      style={{
        background: disconnected
          ? "rgba(255,255,255,0.02)"
          : "linear-gradient(135deg, rgba(0,240,255,0.04), rgba(157,78,221,0.04))",
        border: disconnected
          ? "1px solid rgba(255,255,255,0.06)"
          : "1px solid rgba(0,240,255,0.15)",
      }}
    >
      {/* Header row */}
      <div className="flex items-center justify-between px-4 py-3">
        <div className="flex items-center gap-2.5">
          <div
            className="w-8 h-8 rounded-xl flex items-center justify-center"
            style={{
              background: disconnected
                ? "rgba(255,255,255,0.04)"
                : "rgba(0,240,255,0.1)",
              border: disconnected
                ? "1px solid rgba(255,255,255,0.07)"
                : "1px solid rgba(0,240,255,0.2)",
            }}
          >
            <Smartphone
              size={16}
              style={{ color: disconnected ? "rgba(240,240,255,0.3)" : "#00F0FF" }}
            />
          </div>
          <div>
            <div
              className="text-sm font-display font-semibold"
              style={{ color: disconnected ? "rgba(240,240,255,0.4)" : "rgba(240,240,255,0.9)" }}
            >
              {disconnected ? "No Phone Connected" : status?.model ?? "Android"}
            </div>
            {!disconnected && (
              <div className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.3)" }}>
                Android {status?.android_version} · {status?.serial?.slice(0, 12)}
              </div>
            )}
          </div>
        </div>

        <div className="flex items-center gap-2">
          {/* Status dot */}
          <motion.div
            className="w-2 h-2 rounded-full"
            style={{ background: disconnected ? "#FF4466" : "#00F0FF" }}
            animate={disconnected ? {} : { opacity: [1, 0.4, 1] }}
            transition={{ duration: 2, repeat: Infinity }}
          />

          {/* Refresh */}
          <button
            onClick={handleRefresh}
            className="w-6 h-6 flex items-center justify-center rounded-lg transition-all"
            style={{ color: "rgba(240,240,255,0.3)" }}
            onMouseEnter={(e) =>
              ((e.currentTarget as HTMLElement).style.color = "rgba(240,240,255,0.7)")
            }
            onMouseLeave={(e) =>
              ((e.currentTarget as HTMLElement).style.color = "rgba(240,240,255,0.3)")
            }
          >
            <motion.div animate={refreshing ? { rotate: 360 } : {}} transition={{ duration: 0.6 }}>
              <RefreshCw size={12} />
            </motion.div>
          </button>

          {/* Expand toggle */}
          {!disconnected && (
            <button
              onClick={() => setExpanded((e) => !e)}
              className="w-6 h-6 flex items-center justify-center rounded-lg"
              style={{ color: "rgba(240,240,255,0.35)" }}
            >
              {expanded ? <ChevronUp size={13} /> : <ChevronDown size={13} />}
            </button>
          )}
        </div>
      </div>

      {/* Quick stats row */}
      {!disconnected && status && (
        <div className="flex items-center gap-4 px-4 pb-3">
          {status.battery && (
            <BatteryIcon
              level={status.battery.level}
              charging={status.battery.charging}
            />
          )}
          {status.wifi && (
            <div className="flex items-center gap-1">
              <Wifi size={13} style={{ color: "#9D4EDD" }} />
              <span className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.5)" }}>
                {status.wifi.ssid}
              </span>
            </div>
          )}
          {status.storage && (
            <div className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.3)" }}>
              {status.storage.free_gb}GB free
            </div>
          )}
          <div
            className="ml-auto w-2 h-2 rounded-full"
            style={{
              background: status.screen_on ? "#00F0FF" : "rgba(240,240,255,0.15)",
              boxShadow: status.screen_on ? "0 0 6px rgba(0,240,255,0.6)" : "none",
            }}
            title={status.screen_on ? "Screen ON" : "Screen OFF"}
          />
        </div>
      )}

      {/* Expanded section */}
      <AnimatePresence>
        {expanded && !disconnected && (
          <motion.div
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: "auto", opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.2 }}
            className="overflow-hidden"
          >
            {/* Quick actions grid */}
            <div
              className="px-3 pb-3"
              style={{ borderTop: "1px solid rgba(255,255,255,0.05)" }}
            >
              <div
                className="text-xs font-mono tracking-wider pt-3 pb-2"
                style={{ color: "rgba(240,240,255,0.25)" }}
              >
                QUICK CONTROLS
              </div>
              <div className="grid grid-cols-4 gap-2">
                {QUICK_ACTIONS.map((action) => {
                  const Icon = action.icon;
                  return (
                    <motion.button
                      key={action.intent + action.label}
                      onClick={() => handleQuickAction(action)}
                      whileHover={{ scale: 1.05, y: -1 }}
                      whileTap={{ scale: 0.94 }}
                      className="flex flex-col items-center gap-1.5 p-2 rounded-xl transition-all duration-150"
                      style={{
                        background: "rgba(255,255,255,0.03)",
                        border: "1px solid rgba(255,255,255,0.06)",
                      }}
                      onMouseEnter={(e) => {
                        (e.currentTarget as HTMLElement).style.borderColor =
                          `${action.accent ?? "#9D4EDD"}30`;
                        (e.currentTarget as HTMLElement).style.background =
                          `${action.accent ?? "#9D4EDD"}08`;
                      }}
                      onMouseLeave={(e) => {
                        (e.currentTarget as HTMLElement).style.borderColor =
                          "rgba(255,255,255,0.06)";
                        (e.currentTarget as HTMLElement).style.background =
                          "rgba(255,255,255,0.03)";
                      }}
                    >
                      <Icon size={14} style={{ color: action.accent ?? "#9D4EDD" }} />
                      <span className="text-xs font-display" style={{ color: "rgba(240,240,255,0.5)" }}>
                        {action.label}
                      </span>
                    </motion.button>
                  );
                })}
              </div>

              {/* Action result */}
              <AnimatePresence>
                {actionResult && (
                  <motion.div
                    initial={{ opacity: 0, y: 4 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0 }}
                    className="mt-2 px-3 py-2 rounded-xl text-xs font-mono"
                    style={{
                      background: "rgba(0,240,255,0.06)",
                      border: "1px solid rgba(0,240,255,0.15)",
                      color: "#00F0FF",
                    }}
                  >
                    {actionResult}
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Disconnected hint */}
      {disconnected && (
        <div className="px-4 pb-3">
          <p className="text-xs font-mono" style={{ color: "rgba(240,240,255,0.25)" }}>
            Connect via USB · Enable USB Debugging on your phone · Run{" "}
            <span className="font-semibold" style={{ color: "rgba(157,78,221,0.7)" }}>
              adb devices
            </span>{" "}
            to verify
          </p>
        </div>
      )}
    </motion.div>
  );
}
