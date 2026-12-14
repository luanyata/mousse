import { GoogleGenAI, Modality, type FunctionDeclaration, type LiveServerMessage, type Session } from "@google/genai";
import type { ServerWebSocket, WebSocketHandler } from "bun";
import { liveSystemInstruction, resolveTools } from "./agent";
import { config } from "./config";

export type Mood = "idle" | "listening" | "thinking" | "speaking" | "happy" | "sleepy";

export interface LiveSocketData {
  userId: string;
}

interface LiveConnection {
  session?: Session;
  pendingAudio: Uint8Array[];
  pendingAudioEnd: boolean;
  closed: boolean;
  isSpeaking: boolean;
  isExecutingTool: boolean;
  usedToolInTurn: boolean;
  outputTranscript: string;
  startedAt: number;
  messageQueue: Promise<void>;
}

const TOOL_TIMEOUT_MS = 15_000;

function withTimeout<T>(promise: Promise<T>, ms: number, label: string): Promise<T> {
  return new Promise<T>((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`${label} timed out after ${ms}ms`)), ms);
    promise.then(
      (value) => {
        clearTimeout(timer);
        resolve(value);
      },
      (error) => {
        clearTimeout(timer);
        reject(error);
      },
    );
  });
}

const ai = new GoogleGenAI({ apiKey: process.env.GOOGLE_API_KEY, apiVersion: "v1beta" });

function sendEvent(ws: ServerWebSocket<LiveSocketData>, payload: Record<string, unknown>): void {
  if (ws.readyState !== 1) return;
  ws.send(JSON.stringify(payload));
}

function sendMood(ws: ServerWebSocket<LiveSocketData>, mood: Mood): void {
  sendEvent(ws, { type: "state", mood });
}

function forwardAudioChunk(session: Session, chunk: Uint8Array): void {
  session.sendRealtimeInput({
    audio: {
      mimeType: "audio/pcm;rate=16000",
      data: Buffer.from(chunk).toString("base64"),
    },
  });
}

async function openGeminiLiveSession(ws: ServerWebSocket<LiveSocketData>, state: LiveConnection): Promise<void> {
  const adkTools = await resolveTools(ws.data.userId);
  if (state.closed) return;

  const toolByName = new Map(adkTools.map((tool) => [tool.name, tool]));
  const functionDeclarations = adkTools
    .map((tool) => tool._getDeclaration() as unknown as FunctionDeclaration | undefined)
    .filter((declaration): declaration is FunctionDeclaration => Boolean(declaration));

  const session = await ai.live.connect({
    model: config.liveModel,
    config: {
      responseModalities: [Modality.AUDIO],
      speechConfig: { voiceConfig: { prebuiltVoiceConfig: { voiceName: config.ttsVoice } } },
      outputAudioTranscription: {},
      inputAudioTranscription: {},
      contextWindowCompression: { slidingWindow: {} },
      realtimeInputConfig: {
        automaticActivityDetection: {
          silenceDurationMs: 700,
        },
      },
      systemInstruction: liveSystemInstruction(),
      tools: functionDeclarations.length > 0 ? [{ functionDeclarations }] : undefined,
    },
    callbacks: {
      onmessage: (message) => {
        state.messageQueue = state.messageQueue
          .then(() => handleServerMessage(ws, state, toolByName, message))
          .catch((error) => console.error("[live] message handler error:", error));
      },
      onerror: (error) => {
        console.error("[live] gemini error:", error.message ?? error);
        sendEvent(ws, { type: "error", message: "Erro na conexão com o Mousse." });
      },
      onclose: (event) => {
        console.log(`[live] gemini closed (${event.code ?? "?"}): ${event.reason ?? ""}`);
        if (!state.closed) {
          state.closed = true;
          ws.close(1000, "gemini_closed");
        }
      },
    },
  });

  if (state.closed) {
    session.close();
    return;
  }

  state.session = session;
  console.log(`[live] ready user=${ws.data.userId} in ${Date.now() - state.startedAt}ms (tools: ${adkTools.length})`);
  sendEvent(ws, { type: "ready" });

  // Flush any mic frames the Watch already streamed while setup was finishing.
  for (const chunk of state.pendingAudio) {
    forwardAudioChunk(session, chunk);
  }
  state.pendingAudio.length = 0;

  if (state.pendingAudioEnd) {
    state.pendingAudioEnd = false;
    session.sendRealtimeInput({ audioStreamEnd: true });
  }
}

async function handleServerMessage(
  ws: ServerWebSocket<LiveSocketData>,
  state: LiveConnection,
  toolByName: Map<string, Awaited<ReturnType<typeof resolveTools>>[number]>,
  message: LiveServerMessage,
): Promise<void> {
  if (state.closed) return;

  if (message.goAway) {
    console.warn(`[live] gemini goAway timeLeft=${message.goAway.timeLeft ?? "unknown"}`);
    sendEvent(ws, { type: "error", message: "Sessão expirada" });
    state.closed = true;
    ws.close(1000, "gemini_go_away");
    return;
  }

  if (message.toolCallCancellation?.ids?.length) {
    console.log(`[live] toolCallCancellation: ${message.toolCallCancellation.ids.join(", ")}`);
  }

  if (message.toolCall?.functionCalls?.length) {
    state.isExecutingTool = true;
    state.usedToolInTurn = true;
    state.isSpeaking = false;
    sendMood(ws, "thinking");

    const calls = message.toolCall.functionCalls;
    console.log(`[live] toolCall: ${calls.map((c) => c.name).join(", ")}`);

    try {
      const responses = await Promise.all(
        calls.map(async (call) => {
          const tool = call.name ? toolByName.get(call.name) : undefined;
          try {
            const rawResult = tool
              ? await withTimeout(
                  tool.runAsync({ args: call.args ?? {}, toolContext: {} as never }),
                  TOOL_TIMEOUT_MS,
                  call.name ?? "tool",
                )
              : { error: `Unknown tool: ${call.name}` };
            const response: Record<string, unknown> =
              rawResult && typeof rawResult === "object" && !Array.isArray(rawResult)
                ? (rawResult as Record<string, unknown>)
                : { result: rawResult };
            return { id: call.id, name: call.name, response };
          } catch (error) {
            const detail = error instanceof Error ? error.message : String(error);
            console.error(`[live] tool ${call.name ?? "unknown"} failed:`, detail);
            return { id: call.id, name: call.name, response: { error: detail } };
          }
        }),
      );

      if (!state.closed && state.session) {
        state.session.sendToolResponse({ functionResponses: responses });
      }
    } finally {
      state.isExecutingTool = false;
    }
  }

  const content = message.serverContent;
  if (!content) return;

  if (content.interrupted) {
    console.log("[live] interrupted");
    state.isSpeaking = false;
    state.usedToolInTurn = false;
    sendEvent(ws, { type: "interrupted" });
    sendMood(ws, "listening");
  }

  const inText = content.inputTranscription?.text;
  if (inText) {
    console.log(`[live] user: ${inText}`);
  }

  for (const part of content.modelTurn?.parts ?? []) {
    if (part.inlineData?.data) {
      if (!state.isSpeaking) {
        state.isSpeaking = true;
        sendMood(ws, "speaking");
      }
      if (ws.readyState === 1) {
        ws.send(Buffer.from(part.inlineData.data, "base64"));
      }
    }
  }

  const outText = content.outputTranscription?.text;
  if (outText) {
    state.outputTranscript += outText;
    sendEvent(ws, { type: "transcript", text: outText });
  }

  if (content.turnComplete) {
    if (state.isExecutingTool) {
      console.log("[live] ignoring premature turnComplete while tool is executing");
      return;
    }
    const endMood: Mood = state.usedToolInTurn ? "happy" : "listening";
    const spoken = state.outputTranscript.trim();
    console.log(`[live] turnComplete mood=${endMood}${spoken ? ` mousse="${spoken.slice(0, 80)}"` : ""}`);
    state.isSpeaking = false;
    state.usedToolInTurn = false;
    state.outputTranscript = "";
    sendEvent(ws, { type: "turnComplete", mood: endMood });
  }
}

const connections = new WeakMap<ServerWebSocket<LiveSocketData>, LiveConnection>();

export const liveWebSocketHandler: WebSocketHandler<LiveSocketData> = {
  idleTimeout: 120,
  sendPings: true,

  open(ws) {
    const state: LiveConnection = {
      pendingAudio: [],
      pendingAudioEnd: false,
      closed: false,
      isSpeaking: false,
      isExecutingTool: false,
      usedToolInTurn: false,
      outputTranscript: "",
      startedAt: Date.now(),
      messageQueue: Promise.resolve(),
    };
    connections.set(ws, state);
    console.log(`[live] -> watch connected user=${ws.data.userId}`);

    void openGeminiLiveSession(ws, state).catch((error) => {
      console.error("[live] failed to open Gemini Live session:", error);
      sendEvent(ws, { type: "error", message: "Falha ao conectar ao Mousse." });
      ws.close(1011, "live_init_failed");
    });
  },

  message(ws, raw) {
    const state = connections.get(ws);
    if (!state || state.closed) return;

    if (typeof raw !== "string") {
      const chunk = raw instanceof Uint8Array ? raw : new Uint8Array(raw);
      if (chunk.byteLength === 0) return;

      if (state.session) {
        forwardAudioChunk(state.session, chunk);
      } else if (state.pendingAudio.length < 120) {
        state.pendingAudio.push(new Uint8Array(chunk));
      }
      return;
    }

    try {
      const payload = JSON.parse(raw) as { type?: string; text?: string };
      if (payload.type === "audioEnd") {
        console.log("[live] audioEnd");
        if (state.session) {
          state.session.sendRealtimeInput({ audioStreamEnd: true });
        } else {
          state.pendingAudioEnd = true;
        }
      } else if (payload.type === "text" && payload.text && state.session) {
        state.session.sendClientContent({
          turns: [{ role: "user", parts: [{ text: payload.text }] }],
          turnComplete: true,
        });
      } else if (payload.type === "stop") {
        ws.close(1000, "client_stop");
      }
    } catch {
      // Ignore malformed control frames.
    }
  },

  close(ws) {
    const state = connections.get(ws);
    if (!state) return;
    state.closed = true;
    state.pendingAudio.length = 0;
    state.session?.close();
    state.session = undefined;
    console.log(`[live] <- watch disconnected user=${ws.data.userId}`);
  },
};
