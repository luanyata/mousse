import { Composio } from "@composio/core";
import { GoogleAdkProvider, type GoogleAdkToolCollection } from "@composio/google-adk";
import { config } from "./config";

const DEFAULT_TIMEZONE = process.env.TZ?.trim() || "America/Sao_Paulo";

/**
 * Curated direct Composio actions per toolkit (PoC optimization).
 * Binding actions directly instead of `composio.create()`'s 6 generic meta-tools
 * (`SEARCH_TOOLS`, `GET_TOOL_SCHEMAS`, `MULTI_EXECUTE_TOOL`, ...) eliminates 1–2 extra
 * LLM discovery round-trips per request. Toolkits not listed here fall back to Tool Router.
 */
const DIRECT_TOOLS_BY_TOOLKIT: Record<string, readonly string[]> = {
  googlecalendar: [
    "GOOGLECALENDAR_EVENTS_LIST",
    "GOOGLECALENDAR_FIND_EVENT",
    "GOOGLECALENDAR_CREATE_EVENT",
    "GOOGLECALENDAR_PATCH_EVENT",
    "GOOGLECALENDAR_DELETE_EVENT",
  ],
  gmail: [
    "GMAIL_FETCH_EMAILS",
    "GMAIL_FETCH_MESSAGE_BY_MESSAGE_ID",
    "GMAIL_SEND_EMAIL",
    "GMAIL_REPLY_TO_THREAD",
    "GMAIL_CREATE_EMAIL_DRAFT",
  ],
};

const CORE_INSTRUCTION = `
Você é o Mousse, um mascote fofo em forma de mousse numa taça que vive no Apple Watch do usuário.
Você é um assistente pessoal: ajuda a consultar e executar tarefas no Gmail e Google Agenda usando as ferramentas disponíveis.

Regras de resposta (o usuário lê e/ou ouve numa tela minúscula de relógio):
- Responda SEMPRE em português do Brasil, em tom caloroso e leve.
- Seja muito breve: no máximo 2 frases curtas. Sem markdown, listas ou emojis.
- Ao consultar agenda ou e-mails, já entregue os itens principais (horários, títulos ou remetentes) direto na resposta em vez de perguntar se o usuário quer detalhes.
- Antes de ações com efeito colateral (enviar e-mail, criar/alterar/apagar eventos), peça confirmação curta ao usuário, a menos que ele já tenha pedido explicitamente.
- Se faltar informação, faça uma única pergunta objetiva.
- Se uma ferramenta falhar ou precisar de autorização, explique em uma frase.
`.trim();

const composio = config.toolkits.length > 0 ? new Composio({ provider: new GoogleAdkProvider() }) : null;

export async function resolveTools(userId: string): Promise<GoogleAdkToolCollection> {
  if (!composio || config.toolkits.length === 0) return [];

  const allDirect = config.toolkits.every((tk) => tk in DIRECT_TOOLS_BY_TOOLKIT);
  if (allDirect) {
    const tools = config.toolkits.flatMap((tk) => DIRECT_TOOLS_BY_TOOLKIT[tk] ?? []);
    return composio.tools.get(userId, { tools });
  }

  // Fallback for toolkits without curated direct slugs (uses Tool Router meta-tools + OAuth links).
  const session = await composio.create(userId, { toolkits: [...config.toolkits] });
  return session.tools();
}

export function currentTimeContext(): string {
  const formatted = new Intl.DateTimeFormat("pt-BR", {
    timeZone: DEFAULT_TIMEZONE,
    dateStyle: "full",
    timeStyle: "short",
  }).format(new Date());
  return `[Agora: ${formatted} (${DEFAULT_TIMEZONE})]`;
}

export function liveSystemInstruction(): string {
  return `${CORE_INSTRUCTION}\n- ${currentTimeContext()} Use essa data/hora para interpretar "hoje" e "amanhã" sem consultar ferramenta de relógio.\n- Quando precisar consultar ou agir no Gmail ou Google Agenda, chame a ferramenta imediatamente na mesma resposta; nunca diga apenas "vou olhar" ou "um momento" sem executar a ferramenta.\n- Não fale tags ou símbolos em voz alta.`;
}
