import { useCallback, useEffect, useState } from "react";
import { useZabianStore } from "@/store";
import { zabianWS } from "@/lib/websocket";
import { api } from "@/lib/api";

export function useZabian() {
  const {
    addMessage,
    updateLastMessage,
    setOrbMode,
    setBackendStatus,
    setCurrentTranscript,
    setActiveAgents,
    config,
  } = useZabianStore();

  const [inputText, setInputText] = useState("");

  const initializeConnection = useCallback(async () => {
    zabianWS.connect();

    const health = await api.health();
    setBackendStatus({
      connected: health.status === "ok",
      ollama_running: health.ollama,
      version: health.version,
      memory_entries: health.memory_count,
    });

    const unsub = zabianWS.onMessage((msg) => {
      const store = useZabianStore.getState();

      switch (msg.type) {
        case "pong":
          break;

        case "orb_state":
          store.setOrbMode(
            (msg.data as { mode: string }).mode as
              | "idle"
              | "listening"
              | "thinking"
              | "speaking"
              | "error"
          );
          break;

        case "transcription":
          store.setCurrentTranscript((msg.data as { text: string }).text);
          break;

        case "response_start":
          store.addMessage({
            id: crypto.randomUUID(),
            role: "assistant",
            content: "",
            timestamp: Date.now(),
            agentUsed: (msg.data as { agent?: string }).agent,
          });
          store.setOrbMode("speaking");
          break;

        case "response_chunk":
          store.updateLastMessage(
            (store.messages[store.messages.length - 1]?.content ?? "") +
              (msg.data as { chunk: string }).chunk
          );
          break;

        case "response_end":
          store.setOrbMode("idle");
          store.setCurrentTranscript("");
          store.setActiveAgents([]);
          break;

        case "agent_action":
          store.setActiveAgents([
            msg.data as {
              agent: string;
              action: string;
              status: "pending" | "running" | "done" | "error";
            },
          ]);
          break;

        case "error":
          store.setOrbMode("error");
          console.error("[Zabian] Backend error:", msg.data);
          setTimeout(() => store.setOrbMode("idle"), 3000);
          break;
      }
    });

    return unsub;
  }, [setBackendStatus]);

  const sendMessage = useCallback(
    async (text: string) => {
      if (!text.trim()) return;

      addMessage({
        id: crypto.randomUUID(),
        role: "user",
        content: text,
        timestamp: Date.now(),
      });

      setOrbMode("thinking");

      zabianWS.send({
        type: "chat",
        data: {
          message: text,
          config: {
            provider: config.ai.primary_provider,
            model: config.ai.model,
            temperature: config.ai.temperature,
            use_agents: config.ai.use_agents,
            web_search: config.ai.web_search,
            personality: config.personality,
          },
        },
        timestamp: Date.now(),
      });
    },
    [addMessage, setOrbMode, config]
  );

  return {
    initializeConnection,
    sendMessage,
    inputText,
    setInputText,
  };
}
