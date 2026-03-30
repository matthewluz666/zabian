import { useZabianStore } from "@/store";
import type { WSMessage } from "@/types";

const WS_URL = "ws://localhost:8000/ws/zabian";
const RECONNECT_DELAY = 3000;
const MAX_RECONNECTS = 10;

class ZabianWebSocket {
  private ws: WebSocket | null = null;
  private reconnectCount = 0;
  private reconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private messageHandlers: Set<(msg: WSMessage) => void> = new Set();
  private isDestroyed = false;

  connect() {
    if (this.ws?.readyState === WebSocket.OPEN) return;
    try {
      this.ws = new WebSocket(WS_URL);

      this.ws.onopen = () => {
        console.log("[Zabian WS] Connected");
        this.reconnectCount = 0;
        useZabianStore.getState().setBackendStatus({ connected: true });
        this.send({ type: "ping", data: {} });
      };

      this.ws.onclose = (e) => {
        console.log("[Zabian WS] Closed", e.code);
        useZabianStore.getState().setBackendStatus({ connected: false });
        if (!this.isDestroyed) this.scheduleReconnect();
      };

      this.ws.onerror = () => {
        useZabianStore.getState().setBackendStatus({ connected: false });
      };

      this.ws.onmessage = (e) => {
        try {
          const msg: WSMessage = JSON.parse(e.data);
          this.messageHandlers.forEach((h) => h(msg));
        } catch {
          // ignore malformed messages
        }
      };
    } catch (err) {
      console.error("[Zabian WS] Connection error:", err);
      if (!this.isDestroyed) this.scheduleReconnect();
    }
  }

  private scheduleReconnect() {
    if (this.reconnectCount >= MAX_RECONNECTS) return;
    this.reconnectCount++;
    this.reconnectTimer = setTimeout(() => this.connect(), RECONNECT_DELAY);
  }

  send(msg: WSMessage) {
    if (this.ws?.readyState === WebSocket.OPEN) {
      this.ws.send(JSON.stringify(msg));
    }
  }

  sendAudioChunk(chunk: ArrayBuffer) {
    if (this.ws?.readyState === WebSocket.OPEN) {
      this.ws.send(chunk);
    }
  }

  onMessage(handler: (msg: WSMessage) => void) {
    this.messageHandlers.add(handler);
    return () => this.messageHandlers.delete(handler);
  }

  destroy() {
    this.isDestroyed = true;
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    this.ws?.close();
  }
}

export const zabianWS = new ZabianWebSocket();
