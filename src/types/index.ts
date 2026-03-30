export interface Message {
  id: string;
  role: "user" | "assistant" | "system";
  content: string;
  timestamp: number;
  audioUrl?: string;
  emotion?: EmotionState;
  agentUsed?: string;
  thinkingTime?: number;
}

export type EmotionState =
  | "neutral"
  | "happy"
  | "curious"
  | "concerned"
  | "excited"
  | "focused"
  | "playful"
  | "serious";

export type OrbMode = "idle" | "listening" | "thinking" | "speaking" | "error";

export type AppView =
  | "dashboard"
  | "chat"
  | "memory"
  | "creative"
  | "settings";

export interface ZabianConfig {
  personality: PersonalityConfig;
  voice: VoiceConfig;
  ai: AIConfig;
  privacy: PrivacyConfig;
  appearance: AppearanceConfig;
}

export interface PersonalityConfig {
  name: string;
  wit_level: number;
  formality: number;
  proactive_frequency: number;
  catchphrases: string[];
  mood_adaptation: boolean;
}

export interface VoiceConfig {
  wake_word: string;
  always_listen: boolean;
  tts_engine: "piper" | "xtts" | "elevenlabs" | "system";
  tts_voice: string;
  tts_speed: number;
  voice_emotion: boolean;
}

export interface AIConfig {
  primary_provider: "ollama" | "openai" | "anthropic" | "groq" | "google";
  model: string;
  fallback_provider: string;
  fallback_model: string;
  temperature: number;
  max_tokens: number;
  use_agents: boolean;
  web_search: boolean;
}

export interface PrivacyConfig {
  local_only: boolean;
  encrypt_memory: boolean;
  camera_enabled: boolean;
  microphone_enabled: boolean;
  analytics: boolean;
}

export interface AppearanceConfig {
  orb_color_primary: string;
  orb_color_secondary: string;
  theme: "space" | "aurora" | "void";
  particle_density: number;
  reduced_motion: boolean;
}

export interface MemoryEntry {
  id: string;
  content: string;
  summary: string;
  timestamp: number;
  tags: string[];
  importance: number;
  embedding?: number[];
}

export interface AgentAction {
  agent: string;
  action: string;
  status: "pending" | "running" | "done" | "error";
  result?: string;
}

export interface BackendStatus {
  connected: boolean;
  ollama_running: boolean;
  models_loaded: string[];
  memory_entries: number;
  version: string;
}

export interface WSMessage {
  type:
    | "chat"
    | "voice_chunk"
    | "transcription"
    | "response_start"
    | "response_chunk"
    | "response_end"
    | "audio_chunk"
    | "orb_state"
    | "agent_action"
    | "error"
    | "ping"
    | "pong";
  data: unknown;
  timestamp?: number;
}
