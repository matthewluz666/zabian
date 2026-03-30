import { useState } from "react";
import { motion } from "framer-motion";
import {
  User,
  Mic,
  Brain,
  Shield,
  Palette,
  Save,
  RefreshCw,
} from "lucide-react";
import { useZabianStore } from "@/store";

type SettingsTab = "personality" | "voice" | "ai" | "privacy" | "appearance";

const TABS: { id: SettingsTab; label: string; icon: typeof User }[] = [
  { id: "personality", label: "Personality", icon: User },
  { id: "voice", label: "Voice", icon: Mic },
  { id: "ai", label: "AI & Models", icon: Brain },
  { id: "privacy", label: "Privacy", icon: Shield },
  { id: "appearance", label: "Appearance", icon: Palette },
];

function SliderRow({
  label,
  value,
  min = 0,
  max = 10,
  step = 1,
  onChange,
}: {
  label: string;
  value: number;
  min?: number;
  max?: number;
  step?: number;
  onChange: (v: number) => void;
}) {
  return (
    <div className="flex flex-col gap-2">
      <div className="flex items-center justify-between">
        <span className="text-sm font-display" style={{ color: "rgba(240,240,255,0.7)" }}>
          {label}
        </span>
        <span className="text-sm font-mono" style={{ color: "#9D4EDD" }}>
          {value}
        </span>
      </div>
      <input
        type="range"
        min={min}
        max={max}
        step={step}
        value={value}
        onChange={(e) => onChange(Number(e.target.value))}
        className="w-full h-1.5 rounded-full appearance-none cursor-pointer"
        style={{
          background: `linear-gradient(to right, #9D4EDD ${((value - min) / (max - min)) * 100}%, rgba(255,255,255,0.1) 0%)`,
        }}
      />
    </div>
  );
}

function ToggleRow({
  label,
  description,
  value,
  onChange,
}: {
  label: string;
  description?: string;
  value: boolean;
  onChange: (v: boolean) => void;
}) {
  return (
    <div
      className="flex items-center justify-between p-3 rounded-xl"
      style={{ background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.06)" }}
    >
      <div>
        <div className="text-sm font-display" style={{ color: "rgba(240,240,255,0.8)" }}>
          {label}
        </div>
        {description && (
          <div className="text-xs font-mono mt-0.5" style={{ color: "rgba(240,240,255,0.35)" }}>
            {description}
          </div>
        )}
      </div>
      <button
        onClick={() => onChange(!value)}
        className="relative w-10 h-5 rounded-full transition-all duration-300 flex-shrink-0"
        style={{
          background: value
            ? "linear-gradient(135deg, #9D4EDD, #6B21C8)"
            : "rgba(255,255,255,0.08)",
          boxShadow: value ? "0 0 12px rgba(157,78,221,0.4)" : "none",
        }}
      >
        <motion.div
          animate={{ x: value ? 22 : 2 }}
          transition={{ type: "spring", stiffness: 500, damping: 30 }}
          className="absolute top-0.5 w-4 h-4 rounded-full"
          style={{ background: "white" }}
        />
      </button>
    </div>
  );
}

function InputRow({
  label,
  value,
  onChange,
  placeholder,
}: {
  label: string;
  value: string;
  onChange: (v: string) => void;
  placeholder?: string;
}) {
  return (
    <div className="flex flex-col gap-1.5">
      <label className="text-sm font-display" style={{ color: "rgba(240,240,255,0.6)" }}>
        {label}
      </label>
      <input
        value={value}
        onChange={(e) => onChange(e.target.value)}
        placeholder={placeholder}
        className="zabian-input px-3 py-2 text-sm w-full"
      />
    </div>
  );
}

function SelectRow({
  label,
  value,
  options,
  onChange,
}: {
  label: string;
  value: string;
  options: { value: string; label: string }[];
  onChange: (v: string) => void;
}) {
  return (
    <div className="flex flex-col gap-1.5">
      <label className="text-sm font-display" style={{ color: "rgba(240,240,255,0.6)" }}>
        {label}
      </label>
      <select
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className="zabian-input px-3 py-2 text-sm w-full"
        style={{ background: "rgba(255,255,255,0.04)", cursor: "pointer" }}
      >
        {options.map((o) => (
          <option key={o.value} value={o.value} style={{ background: "#0D0D1A" }}>
            {o.label}
          </option>
        ))}
      </select>
    </div>
  );
}

export default function Settings() {
  const { config, setConfig } = useZabianStore();
  const [activeTab, setActiveTab] = useState<SettingsTab>("personality");
  const [saved, setSaved] = useState(false);

  const handleSave = () => {
    setSaved(true);
    setTimeout(() => setSaved(false), 2000);
  };

  return (
    <div className="h-full flex overflow-hidden">
      {/* Tab sidebar */}
      <div
        className="flex-shrink-0 flex flex-col gap-1 p-4 pt-6"
        style={{
          width: 200,
          borderRight: "1px solid rgba(255,255,255,0.06)",
          background: "rgba(10,10,15,0.4)",
        }}
      >
        <div
          className="text-xs font-mono tracking-widest mb-3 px-1"
          style={{ color: "rgba(240,240,255,0.3)" }}
        >
          SETTINGS
        </div>
        {TABS.map((tab) => {
          const Icon = tab.icon;
          const active = activeTab === tab.id;
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              className="flex items-center gap-2.5 px-3 py-2.5 rounded-xl text-left transition-all duration-200"
              style={{
                background: active ? "rgba(157,78,221,0.12)" : "transparent",
                border: active ? "1px solid rgba(157,78,221,0.2)" : "1px solid transparent",
                color: active ? "rgba(240,240,255,0.9)" : "rgba(240,240,255,0.4)",
              }}
            >
              <Icon size={15} />
              <span className="text-sm font-display">{tab.label}</span>
            </button>
          );
        })}
      </div>

      {/* Content */}
      <div className="flex-1 overflow-y-auto p-6">
        <motion.div
          key={activeTab}
          initial={{ opacity: 0, x: 10 }}
          animate={{ opacity: 1, x: 0 }}
          transition={{ duration: 0.2 }}
          className="flex flex-col gap-5 max-w-xl"
        >
          {activeTab === "personality" && (
            <>
              <h2 className="text-lg font-display font-semibold" style={{ color: "rgba(240,240,255,0.9)" }}>
                Personality
              </h2>
              <SliderRow
                label="Wit Level"
                value={config.personality.wit_level}
                onChange={(v) => setConfig({ personality: { ...config.personality, wit_level: v } })}
              />
              <SliderRow
                label="Formality"
                value={config.personality.formality}
                onChange={(v) => setConfig({ personality: { ...config.personality, formality: v } })}
              />
              <SliderRow
                label="Proactivity"
                value={config.personality.proactive_frequency}
                onChange={(v) => setConfig({ personality: { ...config.personality, proactive_frequency: v } })}
              />
              <ToggleRow
                label="Mood Adaptation"
                description="Zabian adapts tone to your current mood"
                value={config.personality.mood_adaptation}
                onChange={(v) => setConfig({ personality: { ...config.personality, mood_adaptation: v } })}
              />
            </>
          )}

          {activeTab === "voice" && (
            <>
              <h2 className="text-lg font-display font-semibold" style={{ color: "rgba(240,240,255,0.9)" }}>
                Voice
              </h2>
              <InputRow
                label="Wake Word"
                value={config.voice.wake_word}
                onChange={(v) => setConfig({ voice: { ...config.voice, wake_word: v } })}
                placeholder="zabian"
              />
              <ToggleRow
                label="Always Listen"
                description="Continuously listen for wake word (battery intensive)"
                value={config.voice.always_listen}
                onChange={(v) => setConfig({ voice: { ...config.voice, always_listen: v } })}
              />
              <SelectRow
                label="TTS Engine"
                value={config.voice.tts_engine}
                onChange={(v) =>
                  setConfig({ voice: { ...config.voice, tts_engine: v as "piper" | "xtts" | "elevenlabs" | "system" } })
                }
                options={[
                  { value: "piper", label: "Piper (Local, Fast)" },
                  { value: "xtts", label: "XTTS v2 (Local, Expressive)" },
                  { value: "elevenlabs", label: "ElevenLabs (Cloud, Best)" },
                  { value: "system", label: "System TTS" },
                ]}
              />
              <SliderRow
                label="Speech Speed"
                value={config.voice.tts_speed}
                min={0.5}
                max={2.0}
                step={0.05}
                onChange={(v) => setConfig({ voice: { ...config.voice, tts_speed: v } })}
              />
            </>
          )}

          {activeTab === "ai" && (
            <>
              <h2 className="text-lg font-display font-semibold" style={{ color: "rgba(240,240,255,0.9)" }}>
                AI & Models
              </h2>
              <SelectRow
                label="Primary Provider"
                value={config.ai.primary_provider}
                onChange={(v) =>
                  setConfig({ ai: { ...config.ai, primary_provider: v as "ollama" | "openai" | "anthropic" | "groq" | "google" } })
                }
                options={[
                  { value: "ollama", label: "Ollama (Local, Private)" },
                  { value: "openai", label: "OpenAI (GPT-4o)" },
                  { value: "anthropic", label: "Anthropic (Claude)" },
                  { value: "groq", label: "Groq (Fast)" },
                  { value: "google", label: "Google (Gemini)" },
                ]}
              />
              <InputRow
                label="Model"
                value={config.ai.model}
                onChange={(v) => setConfig({ ai: { ...config.ai, model: v } })}
                placeholder="llama3.1:8b"
              />
              <SliderRow
                label="Temperature"
                value={config.ai.temperature}
                min={0}
                max={1}
                step={0.05}
                onChange={(v) => setConfig({ ai: { ...config.ai, temperature: v } })}
              />
              <ToggleRow
                label="Multi-Agent Mode"
                description="Use specialized agent swarm for complex tasks"
                value={config.ai.use_agents}
                onChange={(v) => setConfig({ ai: { ...config.ai, use_agents: v } })}
              />
              <ToggleRow
                label="Web Search"
                description="Allow Zabian to search the web for real-time info"
                value={config.ai.web_search}
                onChange={(v) => setConfig({ ai: { ...config.ai, web_search: v } })}
              />
            </>
          )}

          {activeTab === "privacy" && (
            <>
              <h2 className="text-lg font-display font-semibold" style={{ color: "rgba(240,240,255,0.9)" }}>
                Privacy & Security
              </h2>
              <ToggleRow
                label="Local Only Mode"
                description="Never send data to external APIs"
                value={config.privacy.local_only}
                onChange={(v) => setConfig({ privacy: { ...config.privacy, local_only: v } })}
              />
              <ToggleRow
                label="Encrypt Memory"
                description="Encrypt all stored memories with AES-256"
                value={config.privacy.encrypt_memory}
                onChange={(v) => setConfig({ privacy: { ...config.privacy, encrypt_memory: v } })}
              />
              <ToggleRow
                label="Camera Access"
                description="Enable emotion detection via webcam"
                value={config.privacy.camera_enabled}
                onChange={(v) => setConfig({ privacy: { ...config.privacy, camera_enabled: v } })}
              />
              <ToggleRow
                label="Microphone Access"
                description="Enable voice input and wake word detection"
                value={config.privacy.microphone_enabled}
                onChange={(v) => setConfig({ privacy: { ...config.privacy, microphone_enabled: v } })}
              />
            </>
          )}

          {activeTab === "appearance" && (
            <>
              <h2 className="text-lg font-display font-semibold" style={{ color: "rgba(240,240,255,0.9)" }}>
                Appearance
              </h2>
              <SelectRow
                label="Theme"
                value={config.appearance.theme}
                onChange={(v) => setConfig({ appearance: { ...config.appearance, theme: v as "space" | "aurora" | "void" } })}
                options={[
                  { value: "space", label: "Deep Space (Default)" },
                  { value: "aurora", label: "Aurora Borealis" },
                  { value: "void", label: "The Void (Ultra Dark)" },
                ]}
              />
              <SliderRow
                label="Particle Density"
                value={config.appearance.particle_density}
                min={10}
                max={200}
                onChange={(v) => setConfig({ appearance: { ...config.appearance, particle_density: v } })}
              />
              <ToggleRow
                label="Reduced Motion"
                description="Disable animations (accessibility)"
                value={config.appearance.reduced_motion}
                onChange={(v) => setConfig({ appearance: { ...config.appearance, reduced_motion: v } })}
              />
            </>
          )}

          {/* Save button */}
          <motion.button
            onClick={handleSave}
            whileHover={{ scale: 1.01 }}
            whileTap={{ scale: 0.98 }}
            className="flex items-center justify-center gap-2 py-2.5 px-6 rounded-xl mt-2 transition-all duration-300"
            style={{
              background: saved
                ? "rgba(0,240,255,0.1)"
                : "linear-gradient(135deg, #9D4EDD, #6B21C8)",
              border: saved ? "1px solid rgba(0,240,255,0.3)" : "none",
              color: saved ? "#00F0FF" : "white",
              boxShadow: saved ? "none" : "0 0 20px rgba(157,78,221,0.4)",
            }}
          >
            {saved ? <RefreshCw size={15} /> : <Save size={15} />}
            <span className="font-display font-medium text-sm">
              {saved ? "Saved!" : "Save Changes"}
            </span>
          </motion.button>
        </motion.div>
      </div>
    </div>
  );
}
