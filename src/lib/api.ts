const BASE_URL = "http://localhost:8000/api";

type FetchOptions = RequestInit & { timeout?: number };

async function fetchWithTimeout(url: string, opts: FetchOptions = {}) {
  const { timeout = 30000, ...rest } = opts;
  const controller = new AbortController();
  const id = setTimeout(() => controller.abort(), timeout);
  try {
    const res = await fetch(url, { ...rest, signal: controller.signal });
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    return res;
  } finally {
    clearTimeout(id);
  }
}

export const api = {
  async get<T>(path: string): Promise<T> {
    const res = await fetchWithTimeout(`${BASE_URL}${path}`);
    return res.json();
  },

  async post<T>(path: string, body: unknown): Promise<T> {
    const res = await fetchWithTimeout(`${BASE_URL}${path}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });
    return res.json();
  },

  async postForm<T>(path: string, form: FormData): Promise<T> {
    const res = await fetchWithTimeout(`${BASE_URL}${path}`, {
      method: "POST",
      body: form,
    });
    return res.json();
  },

  async health(): Promise<{ status: string; ollama: boolean; version: string; memory_count: number }> {
    try {
      return await this.get("/health");
    } catch {
      return { status: "offline", ollama: false, version: "0.0.0", memory_count: 0 };
    }
  },
};
