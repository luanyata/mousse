//
//  MousseLiveClient.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import AVFoundation
import Foundation
import Network

nonisolated enum MousseLiveFailure: Error, Sendable {
    case microphoneSetupFailed(String)
    case unauthorized
    case networkBlocked(String)
    case serverError(String)

    var userMessage: String {
        switch self {
        case .microphoneSetupFailed:
            return "Erro no microfone"
        case .unauthorized:
            return "Token inválido"
        case .networkBlocked:
            return "Sem conexão"
        case .serverError(let message):
            return message
        }
    }
}

nonisolated enum MousseLiveEvent: Sendable {
    case connected
    case ready
    case mood(String)
    case transcriptDelta(String)
    case interrupted
    case turnAudioDrained(nextMood: String)
    case failure(MousseLiveFailure)
    case closed
}

/// Manages real-time bidirectional voice streaming (`Watch ⇄ Backend Bun ⇄ Gemini Live API`).
@MainActor
final class MousseLiveClient {
    private var bridge: MousseLiveBridge?

    var isActive: Bool { bridge != nil }

    func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start(
        url: URL = MousseBackendConfiguration.liveWebSocketURL,
        apiToken: String = MousseBackendConfiguration.apiToken,
        autoReconnect: Bool = false,
        onEvent: @escaping @MainActor (MousseLiveEvent) -> Void
    ) {
        stop()

        let newBridge = MousseLiveBridge(url: url, apiToken: apiToken, autoReconnect: autoReconnect) { event in
            Task { @MainActor in
                onEvent(event)
            }
        }
        bridge = newBridge
        newBridge.start()
    }

    func stop() {
        bridge?.stop()
        bridge = nil
    }
}

// MARK: - WebSocket Transport & Session Coordinator

nonisolated private final class MousseLiveBridge: NSObject, URLSessionWebSocketDelegate, @unchecked Sendable {
    private struct ServerEvent: Decodable {
        let type: String
        let mood: String?
        let text: String?
        let message: String?
    }

    private let url: URL
    private let apiToken: String
    private let autoReconnect: Bool
    private let onEvent: @Sendable (MousseLiveEvent) -> Void

    /// Serializes all WebSocket and audio lifecycle state off the main thread.
    private let queue = DispatchQueue(label: "dev.yata.mousse.live", qos: .userInitiated)
    private let maxInFlightSends = 25 // ~5 s of stalled 200 ms mic frames before treating path as dead
    private let maxReconnectAttempts = 3

    private var audioPipeline: MousseAudioPipeline?
    private var wsTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var pingTimer: DispatchSourceTimer?
    private var pingTimeoutWorkItem: DispatchWorkItem?
    private var reconnectPathMonitor: NWPathMonitor?
    private var reconnectFallbackWorkItem: DispatchWorkItem?
    private var pendingFatalFailure: MousseLiveFailure?
    private var fatalDrainTimeoutWorkItem: DispatchWorkItem?

    private var isSocketOpen = false
    private var pendingPreOpenChunks: [Data] = []
    private var inFlightSendCount = 0
    private var reconnectAttempts = 0

    private var isClosed = false
    private var didEmitTerminalEvent = false
    private var pendingTurnEndMood: String?

    init(
        url: URL,
        apiToken: String,
        autoReconnect: Bool,
        onEvent: @escaping @Sendable (MousseLiveEvent) -> Void
    ) {
        self.url = url
        self.apiToken = apiToken
        self.autoReconnect = autoReconnect
        self.onEvent = onEvent
        super.init()
    }

    func start() {
        queue.async { [self] in
            guard !isClosed else { return }

            let pipeline = MousseAudioPipeline(
                queue: queue,
                onMicChunk: { [weak self] chunk in
                    self?.queue.async {
                        guard let self, !self.isClosed else { return }
                        guard let wsTask = self.wsTask, self.isSocketOpen else {
                            if self.pendingPreOpenChunks.count < 8 {
                                self.pendingPreOpenChunks.append(chunk)
                            }
                            return
                        }
                        self.sendWebSocketMessage(.data(chunk), on: wsTask)
                    }
                },
                onPlaybackDrained: { [weak self] in
                    self?.handlePlaybackDrained()
                },
                onFatalError: { [weak self] message in
                    guard let self, !self.isClosed else { return }
                    self.cleanupNetworkAndAudio()
                    self.emitTerminal(.failure(.microphoneSetupFailed(message)))
                }
            )
            audioPipeline = pipeline

            pipeline.activateAndStart { [weak self] in
                guard let self, !self.isClosed else { return }
                self.openWebSocket()
            }
        }
    }

    func stop() {
        queue.async { [self] in
            guard !isClosed else { return }
            isClosed = true
            didEmitTerminalEvent = true
            cleanupNetworkAndAudio()
        }
    }

    // MARK: - WebSocket Transport

    private func openWebSocket() {
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        if !apiToken.isEmpty {
            request.setValue(apiToken, forHTTPHeaderField: "x-mousse-token")
        }

        let delegateQueue = OperationQueue()
        delegateQueue.name = "dev.yata.mousse.live.ws"
        delegateQueue.underlyingQueue = queue

        let configuration = URLSessionConfiguration.default
        configuration.waitsForConnectivity = true
        configuration.allowsConstrainedNetworkAccess = true
        configuration.allowsExpensiveNetworkAccess = true

        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: delegateQueue)
        let task = session.webSocketTask(with: request)
        isSocketOpen = false
        inFlightSendCount = 0
        urlSession = session
        wsTask = task
        task.resume()
        receiveNextMessage(on: task)
    }

    private func sendWebSocketMessage(_ message: URLSessionWebSocketTask.Message, on task: URLSessionWebSocketTask) {
        guard !isClosed, wsTask === task else { return }

        if inFlightSendCount >= maxInFlightSends {
            print("[MousseLive] send backpressure (\(inFlightSendCount) in-flight), treating connection as lost")
            let stalledError = NSError(
                domain: NSURLErrorDomain,
                code: NSURLErrorNetworkConnectionLost,
                userInfo: [NSLocalizedDescriptionKey: "Conexão travada ao enviar áudio"]
            )
            handleConnectionError(stalledError, response: task.response)
            return
        }

        inFlightSendCount += 1
        task.send(message) { [weak self, weak task] error in
            guard let self, let task else { return }
            self.queue.async {
                guard !self.isClosed, self.wsTask === task else { return }
                self.inFlightSendCount = max(0, self.inFlightSendCount - 1)
                if let error {
                    print("[MousseLive] send failed: \(error.localizedDescription)")
                    self.handleConnectionError(error, response: task.response)
                }
            }
        }
    }

    private func startPingTimer(for task: URLSessionWebSocketTask) {
        stopPingTimer()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + .seconds(20), repeating: .seconds(20))
        timer.setEventHandler { [weak self, weak task] in
            guard let self, let task, !self.isClosed, self.wsTask === task else { return }

            let timeoutWork = DispatchWorkItem { [weak self, weak task] in
                guard let self, let task, !self.isClosed, self.wsTask === task else { return }
                print("[MousseLive] ping timed out")
                let timeoutError = NSError(
                    domain: NSURLErrorDomain,
                    code: NSURLErrorTimedOut,
                    userInfo: [NSLocalizedDescriptionKey: "Tempo limite de conexão esgotado"]
                )
                self.handleConnectionError(timeoutError, response: task.response)
            }
            self.pingTimeoutWorkItem?.cancel()
            self.pingTimeoutWorkItem = timeoutWork
            self.queue.asyncAfter(deadline: .now() + .seconds(10), execute: timeoutWork)

            task.sendPing { [weak self, weak task] error in
                guard let self, let task else { return }
                self.queue.async {
                    guard !self.isClosed, self.wsTask === task else { return }
                    self.pingTimeoutWorkItem?.cancel()
                    self.pingTimeoutWorkItem = nil
                    if let error {
                        print("[MousseLive] ping failed: \(error.localizedDescription)")
                        self.handleConnectionError(error, response: task.response)
                    }
                }
            }
        }
        pingTimer = timer
        timer.resume()
    }

    private func stopPingTimer() {
        pingTimer?.cancel()
        pingTimer = nil
        pingTimeoutWorkItem?.cancel()
        pingTimeoutWorkItem = nil
    }

    private func handlePlaybackDrained() {
        guard !isClosed else { return }
        if audioPipeline?.isPlaybackEmpty == true {
            if let failure = pendingFatalFailure {
                pendingFatalFailure = nil
                fatalDrainTimeoutWorkItem?.cancel()
                fatalDrainTimeoutWorkItem = nil
                cleanupNetworkAndAudio()
                emitTerminal(.failure(failure))
                return
            }
            if let nextMood = pendingTurnEndMood {
                pendingTurnEndMood = nil
                onEvent(.turnAudioDrained(nextMood: nextMood))
            }
        }
    }

    // MARK: - WebSocket Receiving & Control

    private func receiveNextMessage(on task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            guard let self else { return }
            queue.async {
                guard !self.isClosed, self.wsTask === task else { return }
                switch result {
                case .success(let message):
                    self.handleWebSocketMessage(message)
                    self.receiveNextMessage(on: task)
                case .failure(let error):
                    self.handleConnectionError(error, response: task.response)
                }
            }
        }
    }

    private func handleWebSocketMessage(_ message: URLSessionWebSocketTask.Message) {
        switch message {
        case .data(let pcmData):
            audioPipeline?.appendPlaybackPCM(pcmData)
        case .string(let jsonText):
            guard let data = jsonText.data(using: .utf8),
                  let event = try? JSONDecoder().decode(ServerEvent.self, from: data)
            else { return }

            switch event.type {
            case "ready":
                reconnectAttempts = 0
                onEvent(.ready)
            case "state":
                if let mood = event.mood {
                    onEvent(.mood(mood))
                }
            case "transcript":
                if let text = event.text {
                    onEvent(.transcriptDelta(text))
                }
            case "interrupted":
                audioPipeline?.clearPlayback()
                pendingTurnEndMood = nil
                onEvent(.interrupted)
            case "turnComplete":
                let nextMood = event.mood ?? "listening"
                if audioPipeline?.isPlaybackEmpty != false {
                    pendingTurnEndMood = nil
                    onEvent(.turnAudioDrained(nextMood: nextMood))
                } else {
                    pendingTurnEndMood = nextMood
                }
            case "error":
                onEvent(.failure(.serverError(event.message ?? "Erro no Mousse")))
            default:
                break
            }
        @unknown default:
            break
        }
    }

    // MARK: - URLSessionWebSocketDelegate

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        queue.async { [self] in
            guard !isClosed, wsTask === webSocketTask else { return }
            print("[MousseLive] WebSocket opened")
            isSocketOpen = true
            startPingTimer(for: webSocketTask)
            onEvent(.connected)

            for chunk in pendingPreOpenChunks {
                sendWebSocketMessage(.data(chunk), on: webSocketTask)
            }
            pendingPreOpenChunks.removeAll(keepingCapacity: false)
        }
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        queue.async { [self] in
            guard !isClosed, wsTask === webSocketTask else { return }
            let reasonText = reason.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            print("[MousseLive] WebSocket closed code=\(closeCode.rawValue) reason=\(reasonText)")
            cleanupNetworkAndAudio()
            emitTerminal(.closed)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let error else { return }
        queue.async { [self] in
            guard !isClosed, wsTask === task else { return }
            handleConnectionError(error, response: task.response)
        }
    }

    private func handleConnectionError(_ error: Error, response: URLResponse?) {
        let nsError = error as NSError
        print("[MousseLive] connection error domain=\(nsError.domain) code=\(nsError.code) desc=\(nsError.localizedDescription)")

        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            cleanupNetworkAndAudio()
            emitTerminal(.failure(.unauthorized))
            return
        }

        let shouldReconnect = autoReconnect
            && reconnectAttempts < maxReconnectAttempts
            && !isClosed
            && (audioPipeline?.isRunning == true)

        if shouldReconnect {
            reconnectAttempts += 1
            let minDelayMs = [1200, 2500, 4000][min(reconnectAttempts - 1, 2)]
            print("[MousseLive] transient network error, waiting for network path to reconnect (attempt \(reconnectAttempts)/\(maxReconnectAttempts))...")
            cleanupWebSocketOnly()
            if audioPipeline?.isPlaybackEmpty != false {
                onEvent(.mood("listening"))
            }
            scheduleReconnectWhenPathReady(minDelayMs: minDelayMs)
            return
        }

        let failure = MousseLiveFailure.networkBlocked(nsError.localizedDescription)
        if audioPipeline?.isPlaybackEmpty == false {
            print("[MousseLive] connection lost while buffered audio is still playing; waiting for drain")
            cleanupWebSocketOnly()
            pendingFatalFailure = failure
            let drainTimeout = DispatchWorkItem { [weak self] in
                guard let self, !self.isClosed, let pending = self.pendingFatalFailure else { return }
                self.pendingFatalFailure = nil
                self.cleanupNetworkAndAudio()
                self.emitTerminal(.failure(pending))
            }
            fatalDrainTimeoutWorkItem?.cancel()
            fatalDrainTimeoutWorkItem = drainTimeout
            queue.asyncAfter(deadline: .now() + .seconds(8), execute: drainTimeout)
            return
        }

        cleanupNetworkAndAudio()
        emitTerminal(.failure(failure))
    }

    private func emitTerminal(_ event: MousseLiveEvent) {
        guard !didEmitTerminalEvent else { return }
        didEmitTerminalEvent = true
        isClosed = true
        fatalDrainTimeoutWorkItem?.cancel()
        fatalDrainTimeoutWorkItem = nil
        pendingFatalFailure = nil
        onEvent(event)
    }

    private func scheduleReconnectWhenPathReady(minDelayMs: Int) {
        stopReconnectMonitor()
        let earliest = DispatchTime.now() + .milliseconds(minDelayMs)
        let monitor = NWPathMonitor()
        reconnectPathMonitor = monitor

        let fallback = DispatchWorkItem { [weak self] in
            guard let self, !self.isClosed else { return }
            self.stopReconnectMonitor()
            self.openWebSocket()
        }
        reconnectFallbackWorkItem = fallback
        queue.asyncAfter(deadline: .now() + .seconds(8), execute: fallback)

        monitor.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            guard let self else { return }
            self.queue.async {
                guard !self.isClosed, self.reconnectPathMonitor === monitor else { return }
                self.stopReconnectMonitor()
                self.queue.asyncAfter(deadline: earliest) {
                    guard !self.isClosed else { return }
                    self.openWebSocket()
                }
            }
        }
        monitor.start(queue: queue)
    }

    private func stopReconnectMonitor() {
        reconnectPathMonitor?.cancel()
        reconnectPathMonitor = nil
        reconnectFallbackWorkItem?.cancel()
        reconnectFallbackWorkItem = nil
    }

    private func cleanupWebSocketOnly() {
        stopPingTimer()
        stopReconnectMonitor()
        isSocketOpen = false
        pendingPreOpenChunks.removeAll(keepingCapacity: false)
        inFlightSendCount = 0
        wsTask?.cancel(with: .normalClosure, reason: nil)
        wsTask = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
    }

    private func cleanupNetworkAndAudio() {
        cleanupWebSocketOnly()
        audioPipeline?.stop()
        audioPipeline = nil
    }
}
