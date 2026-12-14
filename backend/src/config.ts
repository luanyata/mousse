/** Typed, validated environment configuration. */

function requireEnv(name: string): string {
  const value = process.env[name]?.trim();
  if (!value) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

function listEnv(name: string, fallback: string[] = []): string[] {
  const raw = process.env[name]?.trim();
  if (!raw) return fallback;
  return raw
    .split(",")
    .map((item) => item.trim())
    .filter(Boolean);
}

export const config = {
  port: Number(process.env.PORT ?? 8080),
  /** Bidirectional audio model used by the `/live` WebSocket relay. */
  liveModel: process.env.GEMINI_LIVE_MODEL?.trim() || "gemini-3.1-flash-live-preview",
  /** Shared secret the Watch app sends in `x-mousse-token`. Empty disables auth (local dev only). */
  apiToken: process.env.MOUSSE_API_TOKEN?.trim() ?? "",
  /** Composio toolkits exposed to the agent (e.g. googlecalendar, gmail). Empty = no external tools. */
  toolkits: listEnv("COMPOSIO_TOOLKITS"),
  /** Prebuilt Gemini voice name used by the Live API. */
  ttsVoice: process.env.GEMINI_TTS_VOICE?.trim() || "Kore",
} as const;

/** Validates variables that must exist before the server can answer live turns. */
export function assertRuntimeEnv(): void {
  requireEnv("GOOGLE_API_KEY");
  if (config.toolkits.length > 0) {
    requireEnv("COMPOSIO_API_KEY");
  }
}
