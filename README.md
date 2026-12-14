# Mousse

Agente pessoal de IA no **Apple Watch**, representado por um mascote em forma da sobremesa mousse. Você conversa por voz em tempo real direto do pulso e ele responde com áudio natural e expressões — conectado ao **Gmail** e ao **Google Agenda**.

> **Status:** Prova de conceito (PoC) validada em **Apple Watch físico** (Series 9) com streaming bidirecional de áudio via WebSocket (**Gemini Live API**) e backend em Bun/TypeScript pronto para Cloud Run.

<p align="center">
  <img src="docs/images/hero-flavors.png" alt="O Mousse no Apple Watch nos sabores Limão, Chocolate, Morango e Maracujá" width="860">
</p>

---

## Motivação

O nome **Mousse** nasceu como um trocadilho com o **Muse / Muse Charm** da Meta — inspiração direta para o projeto. A ideia foi tirar o agente de IA do formato tradicional de chat e levá-lo para o pulso com presença visual, voz em tempo real e resposta rápida, usando um mascote inspirado na sobremesa.

Rodar isso direto no Apple Watch impõe duas restrições de engenharia que definiram a arquitetura:

1. **Restrições de tela e interação:** digitar no relógio é inviável e ler blocos longos de texto cansa rápido. A interface prioriza **gestos nativos** (segurar para falar, duplo toque para conversa contínua, cafuné, inclinação do pulso) e respostas curtas, limitadas a **no máximo duas frases**.
2. **Sandbox e regras de rede do watchOS (TN3135):** apps no watchOS não controlam outros aplicativos instalados (como Gmail ou Google Agenda), e a nota técnica **TN3135** bloqueia conexões WebSocket no hardware físico (`ENETDOWN`), *exceto* quando há uma sessão de streaming de áudio ativa. Por isso, o relógio fala via WebSocket com um **relay próprio em Bun/TypeScript**, que gerencia a conexão com a **Gemini Live API**, protege as chaves de API e executa as ações do **Composio** via OAuth.

---

## Tecnologias

| Tecnologia | Papel no projeto |
|---|---|
| **Swift & SwiftUI (watchOS)** | App nativo no Apple Watch: renderização vetorial do mascote com `TimelineView`, pipeline contínuo de áudio (`AVAudioEngine`, `AVAudioSourceNode`, AEC), captura de gestos e leitura de sensores via `CoreMotion`. |
| **Bun** | Runtime do backend e servidor HTTP/WebSocket nativo (`Bun.serve`), responsável pelo relay de baixa latência entre o relógio e a Gemini Live API sem dependências externas de servidor. |
| **TypeScript** | Tipagem ponta a ponta no servidor, garantindo contratos consistentes entre eventos WebSocket, payloads de áudio/controle e schemas das ferramentas executadas pelo agente. |
| **Gemini Live API** | Motor conversacional multimodal em tempo real (`v1beta` via WebSocket) com áudio bidirecional nativo (PCM 16 kHz / 24 kHz) e suporte a interrupção (*barge-in*). |
| **Composio (`@composio/google-adk`)** | Camada de integração e autenticação OAuth por usuário (`userId`) via [composio.dev](https://composio.dev), expondo ações diretas de **Gmail** e **Google Agenda** (além de outros toolkits) como *tools* nativas na sessão Live. |

---

## Arquitetura

```
┌─────────────────────────────────┐  WebSocket GET /live?userId=...  ┌────────────────────────────────────┐
│         Apple Watch App         │ ── PCM 16 kHz + controle JSON ─▶ │         Backend (Bun + TS)         │
│    SwiftUI + AVAudioEngine      │                                  │                                    │
│                                 │ ◀─ PCM 24 kHz + mood/legenda ─── │ Relay ⇄ Gemini Live API (v1beta)   │
│ • Mascote animado (TimelineView)│                                  │  ├─ Áudio bidirecional + barge-in  │
│ • AVAudioSourceNode + AEC       │                                  │  └─ Composio (@composio/google-adk)│
│ • Gestos & CoreMotion           │                                  └────────────────────────────────────┘
└─────────────────────────────────┘                                                    │
                                                                                       ▼
                                                                            Gmail & Google Agenda (OAuth)
```

### Streaming de áudio no Watch (`MousseLiveClient`)
Para que o watchOS libere o `URLSessionWebSocketTask` em hardware real segundo a **TN3135** (e mantenha a sessão estável mesmo se o pulso baixar), a implementação em [`MousseLiveClient.swift`](mousse%20Watch%20App/Services/Live/MousseLiveClient.swift) e [`MousseAudioPipeline.swift`](mousse%20Watch%20App/Services/Live/MousseAudioPipeline.swift) depende de três configurações:

1. **`UIBackgroundModes = ["audio"]`** declarado em [`mousse-Watch-App-Info.plist`](mousse-Watch-App-Info.plist).
2. **Ativação assíncrona da `AVAudioSession`:** usa `session.activate(options: []) { ... }` (categoria `.playAndRecord`, modo `.spokenAudio`) antes de abrir o WebSocket. A chamada síncrona `setActive(true)` falha na negociação de rota da TN3135 e dispara `ENETDOWN` no relógio físico.
3. **Pipeline `AVAudioEngine` contínuo:**
   - **Saída (`AVAudioSourceNode` + ring buffer):** entrega continuamente chunks **PCM 24 kHz** recebidos da Gemini Live API (ou silêncio enquanto aguarda), mantendo o estado de *audio streaming* ativo e limpando o buffer imediatamente em eventos de interrupção (`interrupted`).
   - **Entrada (`inputNode` tap + `AVAudioConverter` + AEC):** ativa `setVoiceProcessingEnabled(true)` quando disponível para cancelamento de eco e converte a captura do microfone em blocos binários **PCM 16 kHz mono 16-bit LE** enviados pelo WebSocket.

### Papel do Relay no Backend
- **Isolamento de credenciais:** mantém `GOOGLE_API_KEY` e `COMPOSIO_API_KEY` exclusivamente no servidor, sem expor segredos no app do relógio.
- **Buffer de inicialização:** retém os primeiros frames de áudio vindos do Watch enquanto o handshake WebSocket com a Gemini Live API conclui (~1s), evitando perda das primeiras sílabas.

---

## Experiência no Apple Watch

<p align="center">
  <img src="docs/images/conversation.png" alt="Fluxo de uma conversa: o Mousse ouvindo, pensando e respondendo com um balão de texto" width="720">
  <br>
  <sub>Segurar ou dar duplo toque para falar → o Mousse consulta as ferramentas → responde com áudio e legenda ao vivo.</sub>
</p>

### Gestos e controles
| Gesto | Ação |
|---|---|
| **Segurar na tela** | Inicia a conversa contínua por turnos (ao soltar o dedo, continua ouvindo; toque rápido encerra) |
| **Duplo toque** *(polegar + indicador, Series 9 / Ultra 2+)* | Inicia ou encerra a conversa contínua *(hands-free)* com múltiplos turnos e interrupção (*barge-in*) |
| **Toque rápido** | Faz carinho no mascote; durante uma conversa ativa ou resposta, encerra a sessão e limpa o balão |
| **Passar o dedo (cafuné)** | O mousse acompanha o dedo com o olhar e o corpo, com retorno háptico |
| **Deslizar na horizontal** | Alterna o sabor do mousse e exibe o balão do sabor (toque no balão abre o seletor completo) |
| **Inclinar ou chacoalhar o pulso** | Paralaxe reativa ao movimento e reação alegre ao chacoalhar |
| **Coroa Digital** | Percorre os humores do mascote manualmente |

### Sabores disponíveis

<img src="docs/images/flavor-picker.png" alt="Seletor de sabores com Limão, Chocolate e Morango" width="220" align="right">

- **Limão** (`lime`) — cítrico e refrescante
- **Chocolate** (`chocolate`) — cremoso e intenso
- **Morango** (`strawberry`) — doce e suave
- **Maracujá** (`passionFruit`) — calminho e tropical

Deslize na horizontal para trocar de sabor ou toque no balão para abrir o seletor completo.

<br clear="right">

### Humores (`MousseMood`)

<p align="center">
  <img src="docs/images/moods.png" alt="Humores do Mousse: ouvindo, pensando, falando, feliz e com sono" width="860">
</p>

O mascote reflete tanto as interações locais quanto os estados recebidos pelo WebSocket: `idle` (*Tranquilo*), `listening` (*Ouvindo...*), `thinking` (*Pensando...*), `speaking` (*Falando*), `happy` (*Feliz!*) e `sleepy` (*Com sono*).

---

## Estrutura do repositório

```
mousse/
├── README.md                              # Visão geral, arquitetura e guia de uso
├── docs/images/                           # Capturas do app usadas neste README
├── mousse.xcodeproj/                      # Projeto Xcode (watchOS)
├── mousse-Watch-App-Info.plist            # Permissões de rede local + UIBackgroundModes (audio)
├── mousse Watch App/                      # Aplicativo watchOS (SwiftUI)
│   ├── App/
│   │   └── mousseApp.swift                # Ponto de entrada do app
│   ├── Models/
│   │   ├── MousseFlavor.swift             # Paletas e sabores
│   │   └── MousseMood.swift               # Estados emocionais e operacionais
│   ├── Features/
│   │   ├── Home/
│   │   │   ├── ContentView.swift          # Layout principal e gestos
│   │   │   ├── MousseSessionViewModel.swift # Máquina de estados, timers e sessão de voz
│   │   │   └── MousseBottomPillView.swift # Pílulas de status, sabor, aviso e legenda
│   │   ├── Creature/
│   │   │   ├── MousseCreatureView.swift   # Orquestração da TimelineView e física
│   │   │   ├── MousseGlassView.swift      # Camadas da taça de vidro
│   │   │   ├── MousseFaceView.swift       # Olhos, boca e bochechas
│   │   │   ├── MousseToppingsView.swift   # Coroa e confeitos por sabor
│   │   │   ├── MousseMoodEffectsView.swift # Aura e efeitos de humor
│   │   │   └── MousseShapes.swift         # Formas vetoriais (Shape)
│   │   └── Flavors/
│   │       └── FlavorPickerView.swift     # Lista de seleção de sabores
│   └── Services/
│       ├── Config/
│       │   ├── MousseBackendConfiguration.swift # Leitura de URL HTTP/WS, token e userId
│       │   └── MousseLocalConfig.example.plist  # Modelo para MousseLocalConfig.plist (ignorado no Git)
│       ├── Live/
│       │   ├── MousseLiveClient.swift     # WebSocket /live, keepalive e reconexão
│       │   ├── MousseAudioPipeline.swift  # AVAudioSession + AVAudioEngine (PCM 16/24 kHz)
│       │   └── PCMPlaybackRingBuffer.swift # Ring buffer 24 kHz lock-safe
│       └── Sensors/
│           └── MotionTiltObserver.swift   # CoreMotion (inclinação e shake)
└── backend/                               # Servidor Bun + TypeScript
    ├── README.md                          # Detalhes da API, decisões da PoC e Cloud Run
    ├── Dockerfile                         # Container pronto para Cloud Run
    ├── scripts/connect.ts                 # Helper para gerar links OAuth do Composio
    └── src/
        ├── index.ts                       # Servidor HTTP + WebSocket (/health, /live)
        ├── live.ts                        # Relay WebSocket ⇄ Gemini Live API + tools
        ├── agent.ts                       # Instruções do agente e ações diretas do Composio
        └── config.ts                      # Configuração por variáveis de ambiente
```

---

## Como rodar

### 1. Backend
```bash
cd backend
cp .env.example .env   # preencha GOOGLE_API_KEY e COMPOSIO_API_KEY (obtida em composio.dev)
bun install
bun scripts/connect.ts <user-id>   # gera os links OAuth no terminal para Gmail e Google Agenda (padrão: default-user)
bun run dev
```
Para conectar outras ferramentas além de Gmail e Google Agenda, basta explorar os toolkits disponíveis em [composio.dev](https://composio.dev) e adicioná-los em `COMPOSIO_TOOLKITS` no `.env`. Consulte [`backend/README.md`](backend/README.md) para detalhes das variáveis de ambiente, contrato da API e deploy no **Cloud Run**.

### 2. Apple Watch App
1. Abra `mousse.xcodeproj` no Xcode.
2. Copie [`mousse Watch App/Services/Config/MousseLocalConfig.example.plist`](mousse%20Watch%20App/Services/Config/MousseLocalConfig.example.plist) para `mousse Watch App/Services/Config/MousseLocalConfig.plist` (já ignorado no Git) e ajuste conforme o ambiente:
   - `MOUSSE_DEVICE_BASE_URL`: IP local do seu Mac (ex.: `http://192.168.x.x:8080`) para testar no Apple Watch físico na rede local (o simulador usa `http://localhost:8080` automaticamente).
   - `MOUSSE_BASE_URL`: URL HTTPS do Cloud Run em produção — quando preenchida, vale para simulador e dispositivo (`liveWebSocketURL` converte automaticamente para `ws://` ou `wss://`).
   - `MOUSSE_API_TOKEN`: o mesmo valor de `MOUSSE_API_TOKEN` definido no `.env` (se configurado).
   - `MOUSSE_USER_ID`: o mesmo identificador conectado no Composio via `scripts/connect.ts`.
3. Compile e execute o scheme `mousse Watch App` no simulador ou no Apple Watch físico em modo desenvolvedor.

---

## Decisões e limitações da PoC

Trade-offs assumidos para validar a arquitetura sem over-engineering (detalhados em [`backend/README.md`](backend/README.md)):

- **Sessões em memória:** reiniciar o servidor limpa o histórico da conversa.
- **Ações mapeadas manualmente (`composio.tools.get`):** reduz latência ao evitar rodadas extras de descoberta de schema pelo modelo.
- **Restrição da TN3135 no watchOS:** o WebSocket direto do Watch exige sessão de áudio ativa (`UIBackgroundModes = ["audio"]` + `AVAudioSession.activate` assíncrono + fluxo contínuo no `AVAudioSourceNode`). Para manter conexões em segundo plano sem áudio ativo, o caminho seria delegar o transporte ao iPhone via `WatchConnectivity`.
