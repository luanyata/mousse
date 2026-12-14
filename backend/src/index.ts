import { assertRuntimeEnv, config } from "./config";
import { liveWebSocketHandler, type LiveSocketData } from "./live";

assertRuntimeEnv();

function json(body: unknown, status = 200): Response {
  return Response.json(body, { status });
}

function isAuthorized(request: Request): boolean {
  if (!config.apiToken) return true;
  return request.headers.get("x-mousse-token") === config.apiToken;
}

const server = Bun.serve<LiveSocketData>({
  port: config.port,
  websocket: liveWebSocketHandler,
  fetch(request, serverInstance) {
    const url = new URL(request.url);
    const { pathname } = url;

    if (request.method === "GET" && pathname === "/health") {
      return json({ status: "ok" });
    }

    if (request.method === "GET" && pathname === "/live") {
      if (!isAuthorized(request)) return json({ error: "unauthorized" }, 401);

      const userId = url.searchParams.get("userId")?.trim() || "default-user";
      if (serverInstance.upgrade(request, { data: { userId } })) {
        return undefined;
      }
      return json({ error: "websocket_upgrade_failed" }, 400);
    }

    return json({ error: "not_found" }, 404);
  },
});

console.log(
  `Mousse backend listening on :${server.port} (live: ${config.liveModel}, voice: ${config.ttsVoice}, toolkits: ${config.toolkits.join(",") || "none"})`,
);
