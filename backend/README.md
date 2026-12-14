# Mousse — backend

Bun + TypeScript, **Gemini Live API** (`BidiGenerateContent`) e ferramentas via [Composio](https://composio.dev) (`@composio/google-adk`).

## Rodando localmente

```bash
cd backend
cp .env.example .env   # preencha GOOGLE_API_KEY (e COMPOSIO_API_KEY se usar toolkits)
bun install
bun run dev
```

## Variáveis de ambiente

| Variável | Descrição |
|---|---|
| `GOOGLE_API_KEY` | Chave do Gemini (obrigatória) |
| `GEMINI_LIVE_MODEL` | Modelo bidirecional do WebSocket `/live` (padrão `gemini-3.1-flash-live-preview`) |
| `GEMINI_TTS_VOICE` | Voz pré-definida usada pela Live API (padrão `Kore`) |
| `COMPOSIO_API_KEY` | Obrigatória se `COMPOSIO_TOOLKITS` estiver preenchido |
| `COMPOSIO_TOOLKITS` | Toolkits separados por vírgula (ex.: `gmail,googlecalendar`). Vazio = sem ferramentas |
| `MOUSSE_API_TOKEN` | Segredo compartilhado enviado pelo Watch em `x-mousse-token` |
| `PORT` | Porta (padrão `8080`) |

## API

### `GET /health`
`{ "status": "ok" }`

### `GET /live?userId=<userId>` *(WebSocket — canal principal do Watch)*
Header opcional/obrigatório conforme `MOUSSE_API_TOKEN`: `x-mousse-token: <MOUSSE_API_TOKEN>`

Faz o relay bidirecional entre o Watch e a **Gemini Live API** (`BidiGenerateContent`):
- **Watch → Backend:** frames binários PCM 16 kHz mono 16-bit LE (`audio/pcm;rate=16000`) e mensagens JSON `{ "type": "audioEnd" }`, `{ "type": "text", "text": "..." }` ou `{ "type": "stop" }`.
- **Backend → Watch:** frames binários PCM 24 kHz mono 16-bit LE (`audio/pcm;rate=24000`) e eventos JSON:
  - `{ "type": "ready" }`
  - `{ "type": "state", "mood": "thinking" | "speaking" | "listening" }`
  - `{ "type": "transcript", "text": "..." }` *(deltas da transcrição da fala do Mousse)*
  - `{ "type": "interrupted" }` *(quando o usuário interrompe falando por cima)*
  - `{ "type": "turnComplete", "mood": "happy" | "listening" }`
  - `{ "type": "error", "message": "..." }`

## Composio

O `userId` do `/live` é o mesmo usado nas chamadas do Composio: cada usuário conecta suas próprias contas (OAuth). Para autorizar contas antes de usar pela primeira vez, rode `bun scripts/connect.ts <userId>`.

## Decisões de Arquitetura (Prova de Conceito)

1. **Ações diretas do Composio (`composio.tools.get`) em vez de Tool Router (`composio.create`)**
   - *Por quê:* o `composio.create()` expõe apenas 6 *meta-tools* genéricas (`COMPOSIO_SEARCH_TOOLS`, `COMPOSIO_GET_TOOL_SCHEMAS`, `COMPOSIO_MULTI_EXECUTE_TOOL`, etc.), o que exigia várias idas e voltas por pergunta antes de agir.
   - *Trade-off da PoC:* em [`src/agent.ts`](src/agent.ts), mapeamos explicitamente as 10 ações principais de **Google Agenda** (`EVENTS_LIST`, `FIND_EVENT`, `CREATE_EVENT`, `PATCH_EVENT`, `DELETE_EVENT`) e **Gmail** (`FETCH_EMAILS`, `FETCH_MESSAGE_BY_MESSAGE_ID`, `SEND_EMAIL`, `REPLY_TO_THREAD`, `CREATE_EMAIL_DRAFT`) via `composio.tools.get()`. Como `composio.tools.get()` não inclui `COMPOSIO_MANAGE_CONNECTIONS`, o vínculo OAuth deve ser feito antes (`bun scripts/connect.ts`); toolkits extras não mapeados caem automaticamente em `composio.create()`.
2. **Relay WebSocket (`/live`) com Gemini Live API + `UIBackgroundModes: audio` (TN3135)**
   - *Por quê:* no watchOS físico, a Apple bloqueia `URLSessionWebSocketTask` com `ENETDOWN` segundo a nota técnica **TN3135**, *exceto* para apps de streaming de áudio com áudio ativo. O Watch ativa a `AVAudioSession` de forma assíncrona (`activate(options:completionHandler:)`) e mantém o `AVAudioEngine` rendendo áudio contínuo (`AVAudioSourceNode` + tap de captura), enquanto o backend Bun faz o proxy seguro para a **Gemini Live API** sem expor `GOOGLE_API_KEY` no relógio.

## Deploy no Cloud Run

```bash
gcloud run deploy mousse-backend \
  --source backend \
  --region southamerica-east1 \
  --allow-unauthenticated \
  --set-secrets GOOGLE_API_KEY=google-api-key:latest,COMPOSIO_API_KEY=composio-api-key:latest,MOUSSE_API_TOKEN=mousse-token:latest \
  --set-env-vars COMPOSIO_TOOLKITS=gmail,googlecalendar
```
