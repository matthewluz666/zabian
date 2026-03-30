import { create } from "zustand";
import { persist } from "zustand/middleware";
import type {
  Message,
  OrbMode,
  AppView,
  ZabianConfig,
  BackendStatus,
  AgentAction,
  EmotionState,
} from "@/types";

interface ZabianStore {
  messages: Message[];
  orbMode: OrbMode;
  currentView: AppView;
  config: ZabianConfig;
  backendStatus: BackendStatus;
  isListening: boolean;
  isSpeaking: boolean;
  currentTranscript: string;
  activeAgents: AgentAction[];
  currentEmotion: EmotionState;
  audioLevel: number;
  sidebarOpen: boolean;

  addMessage: (msg: Message) => void;
  updateLastMessage: (content: string) => void;
  clearMessages: () => void;
  setOrbMode: (mode: OrbMode) => void;
  setCurrentView: (view: AppView) => void;
  setConfig: (config: Partial<ZabianConfig>) => void;
  setBackendStatus: (status: Partial<BackendStatus>) => void;
  setIsListening: (val: boolean) => void;
  setIsSpeaking: (val: boolean) => void;
  setCurrentTranscript: (t: string) => void;
  setActiveAgents: (agents: AgentAction[]) => void;
  setCurrentEmotion: (e: EmotionState) => void;
  setAudioLevel: (level: number) => void;
  setSidebarOpen: (val: boolean) => void;
}

const DEFAULT_CONFIG: ZabianConfig = {
  personality: {
    name: "Zabian",
    wit_level: 8,
    formality: 3,
    proactive_frequency: 6,
    catchphrases: [
      "Constellation activated.",
      "I see you.",
      "Already on it.",
      "Fascinating.",
    ],
    mood_adaptation: true,
  },
  voice: {
    wake_word: "zabian",
    always_listen: false,
    tts_engine: "piper",
    tts_voice: "en_US-lessac-high",
    tts_speed: 1.05,
    voice_emotion: true,
  },
  ai: {
    primary_provider: "ollama",
    model: "llama3.1:8b",
    fallback_provider: "openai",
    fallback_model: "gpt-4o-mini",
    temperature: 0.85,
    max_tokens: 2048,
    use_agents: true,
    web_search: false,
  },
  privacy: {
    local_only: true,
    encrypt_memory: true,
    camera_enabled: false,
    microphone_enabled: true,
    analytics: false,
  },
  appearance: {
    orb_color_primary: "#9D4EDD",
    orb_color_secondary: "#00F0FF",
    theme: "space",
    particle_density: 80,
    reduced_motion: false,
  },
};

export const useZabianStore = create<ZabianStore>()(
  persist(
    (set) => ({
      messages: [],
      orbMode: "idle",
      currentView: "dashboard",
      config: DEFAULT_CONFIG,
      backendStatus: {
        connected: false,
        ollama_running: false,
        models_loaded: [],
        memory_entries: 0,
        version: "0.1.0",
      },
      isListening: false,
      isSpeaking: false,
      currentTranscript: "",
      activeAgents: [],
      currentEmotion: "neutral",
      audioLevel: 0,
      sidebarOpen: true,

      addMessage: (msg) =>
        set((s) => ({ messages: [...s.messages, msg] })),

      updateLastMessage: (content) =>
        set((s) => {
          const msgs = [...s.messages];
          if (msgs.length > 0) {
            msgs[msgs.length - 1] = { ...msgs[msgs.length - 1], content };
          }
          return { messages: msgs };
        }),

      clearMessages: () => set({ messages: [] }),
      setOrbMode: (orbMode) => set({ orbMode }),
      setCurrentView: (currentView) => set({ currentView }),
      setConfig: (partial) =>
        set((s) => ({ config: { ...s.config, ...partial } })),
      setBackendStatus: (partial) =>
        set((s) => ({ backendStatus: { ...s.backendStatus, ...partial } })),
      setIsListening: (isListening) => set({ isListening }),
      setIsSpeaking: (isSpeaking) => set({ isSpeaking }),
      setCurrentTranscript: (currentTranscript) => set({ currentTranscript }),
      setActiveAgents: (activeAgents) => set({ activeAgents }),
      setCurrentEmotion: (currentEmotion) => set({ currentEmotion }),
      setAudioLevel: (audioLevel) => set({ audioLevel }),
      setSidebarOpen: (sidebarOpen) => set({ sidebarOpen }),
    }),
    {
      name: "zabian-store",
      partialize: (s) => ({ config: s.config, messages: s.messages.slice(-50) }),
    }
  )
);
