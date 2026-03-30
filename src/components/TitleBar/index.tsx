import { invoke } from "@tauri-apps/api/core";
import { Minus, Square, X } from "lucide-react";
import { useZabianStore } from "@/store";

export default function TitleBar() {
  const { backendStatus } = useZabianStore();

  const handleMinimize = () => invoke("minimize_window").catch(console.error);
  const handleMaximize = () => invoke("maximize_window").catch(console.error);
  const handleClose = () => invoke("close_window").catch(console.error);

  return (
    <div
      className="titlebar flex-shrink-0 select-none"
      style={{ borderBottom: "1px solid rgba(255,255,255,0.06)" }}
    >
      {/* Left: logo + name */}
      <div className="flex items-center gap-2 no-drag">
        <div className="relative w-5 h-5">
          <div
            className="absolute inset-0 rounded-full"
            style={{
              background: "radial-gradient(circle, #9D4EDD 0%, #6B21C8 60%, transparent 100%)",
              boxShadow: "0 0 8px rgba(157,78,221,0.8)",
            }}
          />
          <div
            className="absolute inset-0 rounded-full animate-ping"
            style={{
              background: "rgba(157,78,221,0.3)",
              animationDuration: "3s",
            }}
          />
        </div>
        <span
          className="font-display font-semibold text-sm tracking-widest"
          style={{ color: "rgba(240,240,255,0.9)", letterSpacing: "0.25em" }}
        >
          ZABIAN
        </span>
        <span
          className="text-xs font-mono px-1.5 py-0.5 rounded"
          style={{
            color: backendStatus.connected ? "#00F0FF" : "#FF4466",
            background: backendStatus.connected
              ? "rgba(0,240,255,0.1)"
              : "rgba(255,68,102,0.1)",
            border: `1px solid ${backendStatus.connected ? "rgba(0,240,255,0.2)" : "rgba(255,68,102,0.2)"}`,
          }}
        >
          {backendStatus.connected ? "ONLINE" : "OFFLINE"}
        </span>
      </div>

      {/* Center: tagline */}
      <div
        className="absolute left-1/2 -translate-x-1/2 text-xs font-mono"
        style={{ color: "rgba(240,240,255,0.25)", letterSpacing: "0.15em" }}
      >
        the constellation that watches over you
      </div>

      {/* Right: window controls */}
      <div className="flex items-center gap-1 no-drag">
        <button
          onClick={handleMinimize}
          className="w-7 h-7 flex items-center justify-center rounded-md transition-all duration-150"
          style={{ color: "rgba(240,240,255,0.4)" }}
          onMouseEnter={(e) => {
            e.currentTarget.style.background = "rgba(255,255,255,0.08)";
            e.currentTarget.style.color = "rgba(240,240,255,0.9)";
          }}
          onMouseLeave={(e) => {
            e.currentTarget.style.background = "transparent";
            e.currentTarget.style.color = "rgba(240,240,255,0.4)";
          }}
        >
          <Minus size={12} />
        </button>
        <button
          onClick={handleMaximize}
          className="w-7 h-7 flex items-center justify-center rounded-md transition-all duration-150"
          style={{ color: "rgba(240,240,255,0.4)" }}
          onMouseEnter={(e) => {
            e.currentTarget.style.background = "rgba(255,255,255,0.08)";
            e.currentTarget.style.color = "rgba(240,240,255,0.9)";
          }}
          onMouseLeave={(e) => {
            e.currentTarget.style.background = "transparent";
            e.currentTarget.style.color = "rgba(240,240,255,0.4)";
          }}
        >
          <Square size={11} />
        </button>
        <button
          onClick={handleClose}
          className="w-7 h-7 flex items-center justify-center rounded-md transition-all duration-150"
          style={{ color: "rgba(240,240,255,0.4)" }}
          onMouseEnter={(e) => {
            e.currentTarget.style.background = "rgba(255,68,102,0.2)";
            e.currentTarget.style.color = "#FF4466";
          }}
          onMouseLeave={(e) => {
            e.currentTarget.style.background = "transparent";
            e.currentTarget.style.color = "rgba(240,240,255,0.4)";
          }}
        >
          <X size={12} />
        </button>
      </div>
    </div>
  );
}
