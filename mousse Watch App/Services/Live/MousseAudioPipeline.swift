//
//  MousseAudioPipeline.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import AVFoundation
import Foundation

/// Owns the watchOS `AVAudioSession` + continuous `AVAudioEngine` capture/playback pipeline
/// required for TN3135 audio-streaming WebSockets.
nonisolated final class MousseAudioPipeline: @unchecked Sendable {
    private let queue: DispatchQueue
    private let onMicChunk: @Sendable (Data) -> Void
    private let onPlaybackDrained: @Sendable () -> Void
    private let onFatalError: @Sendable (String) -> Void

    private let micLock = NSLock()
    private let ringBuffer = PCMPlaybackRingBuffer()

    private let playbackFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: 24_000,
        channels: 1,
        interleaved: false
    )!
    private let targetInputFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: 16_000,
        channels: 1,
        interleaved: true
    )!
    private let micChunkBytes = 6_400 // ~200 ms of 16 kHz Int16 mono PCM (halves Watch companion proxy frame rate)

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var audioObservers: [NSObjectProtocol] = []

    private var inputConverter: AVAudioConverter?
    private var converterSourceFormat: AVAudioFormat?
    private var pendingMicPCM = Data()
    private var isMicSending = true
    private var isStopped = false

    init(
        queue: DispatchQueue,
        onMicChunk: @escaping @Sendable (Data) -> Void,
        onPlaybackDrained: @escaping @Sendable () -> Void,
        onFatalError: @escaping @Sendable (String) -> Void
    ) {
        self.queue = queue
        self.onMicChunk = onMicChunk
        self.onPlaybackDrained = onPlaybackDrained
        self.onFatalError = onFatalError
    }

    var isRunning: Bool {
        engine?.isRunning == true
    }

    var isPlaybackEmpty: Bool {
        ringBuffer.isEmpty
    }

    func appendPlaybackPCM(_ data: Data) {
        ringBuffer.append(pcm16LEData: data)
    }

    func clearPlayback() {
        ringBuffer.clear()
    }

    /// Activates `AVAudioSession` asynchronously and starts the continuous capture/render engine.
    /// Must be called on `queue`.
    func activateAndStart(onReady: @escaping @Sendable () -> Void) {
        guard !isStopped else { return }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .spokenAudio)
        } catch {
            do {
                try session.setCategory(.playAndRecord, mode: .default)
            } catch {
                print("[MousseLive] setCategory failed: \(error.localizedDescription)")
                onFatalError(error.localizedDescription)
                return
            }
        }

        // Asynchronous `activate(options:)` negotiates watchOS audio routing required by TN3135.
        session.activate(options: []) { [weak self] activated, error in
            guard let self else { return }
            self.queue.async {
                guard !self.isStopped else { return }
                let outputs = session.currentRoute.outputs.map(\.portType.rawValue).joined(separator: ",")
                print("[MousseLive] session activated=\(activated) outputs=[\(outputs)] error=\(error?.localizedDescription ?? "none")")

                guard activated, error == nil else {
                    self.onFatalError(error?.localizedDescription ?? "Falha ao ativar áudio")
                    return
                }

                do {
                    try self.startEngine()
                } catch {
                    print("[MousseLive] audio setup failed: \(error.localizedDescription)")
                    self.stop()
                    self.onFatalError(error.localizedDescription)
                    return
                }

                // Give CoreAudio one brief cycle to render live audio before opening the WebSocket.
                self.queue.asyncAfter(deadline: .now() + .milliseconds(120)) {
                    guard !self.isStopped else { return }
                    onReady()
                }
            }
        }
    }

    /// Stops capture/playback, removes observers, and deactivates the audio session.
    func stop() {
        isStopped = true
        micLock.withLock {
            isMicSending = false
            pendingMicPCM.removeAll(keepingCapacity: false)
            inputConverter = nil
            converterSourceFormat = nil
        }
        ringBuffer.clear()
        removeAudioObservers()
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        sourceNode = nil
        engine = nil
        AVAudioSession.sharedInstance().deactivate(options: .notifyOthersOnDeactivation) { _, _ in }
    }

    // MARK: - Engine Setup & Recovery

    private func startEngine() throws {
        let engine = AVAudioEngine()

        let sourceNode = AVAudioSourceNode(format: playbackFormat) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            let bufferList = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let buffer = bufferList.first,
                  let dst = buffer.mData?.assumingMemoryBound(to: Float.self)
            else {
                return noErr
            }

            let frames = Int(frameCount)
            guard let self else {
                dst.initialize(repeating: 0, count: frames)
                return noErr
            }

            let didDrainSpeech = self.ringBuffer.render(into: dst, frameCount: frames)
            if didDrainSpeech {
                self.queue.async { [weak self] in
                    self?.onPlaybackDrained()
                }
            }
            return noErr
        }

        engine.attach(sourceNode)
        try engine.connectNode(sourceNode, to: engine.mainMixerNode, format: playbackFormat)

        let inputNode = engine.inputNode
        do {
            try inputNode.setVoiceProcessingEnabled(true)
            print("[MousseLive] voice processing enabled")
        } catch {
            print("[MousseLive] voice processing unavailable: \(error.localizedDescription)")
        }

        let hardwareFormat = inputNode.outputFormat(forBus: 0)
        let tapFormat: AVAudioFormat? = (hardwareFormat.sampleRate > 0 && hardwareFormat.channelCount > 0)
            ? hardwareFormat
            : nil
        let bufferFrames: AVAudioFrameCount = tapFormat.map {
            AVAudioFrameCount(max(512, Int($0.sampleRate * 0.08)))
        } ?? 2048

        try inputNode.installAudioTap(onBus: 0, bufferSize: bufferFrames, format: tapFormat) { [weak self] readOnlyBuffer, _ in
            self?.handleCapturedBuffer(AVAudioPCMBuffer(copying: readOnlyBuffer))
        }

        engine.prepare()
        try engine.start()

        self.sourceNode = sourceNode
        self.engine = engine
        installAudioObservers(for: engine)
    }

    private func installAudioObservers(for engine: AVAudioEngine) {
        removeAudioObservers()
        let center = NotificationCenter.default

        let didBecomeInactive = center.addObserver(
            forName: AVAudioSession.didBecomeInactiveNotification,
            object: AVAudioSession.sharedInstance(),
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.queue.async { [weak self] in
                guard let self, !self.isStopped else { return }
                print("[MousseLive] audio session became inactive")
                self.micLock.withLock { self.isMicSending = false }
            }
        }

        let resumptionRecommendation = center.addObserver(
            forName: AVAudioSession.resumptionRecommendationNotification,
            object: AVAudioSession.sharedInstance(),
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.queue.async { [weak self] in
                guard let self, !self.isStopped else { return }
                print("[MousseLive] audio session resumption recommended, restarting engine")
                self.restartEngineIfNeeded()
            }
        }

        let configChange = center.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.queue.async { [weak self] in
                guard let self, !self.isStopped else { return }
                print("[MousseLive] audio engine configuration changed")
                self.restartEngineIfNeeded()
            }
        }

        audioObservers = [didBecomeInactive, resumptionRecommendation, configChange]
    }

    private func removeAudioObservers() {
        let center = NotificationCenter.default
        for observer in audioObservers {
            center.removeObserver(observer)
        }
        audioObservers.removeAll()
    }

    private func restartEngineIfNeeded() {
        guard !isStopped, let engine else { return }
        if !engine.isRunning {
            do {
                try engine.start()
                print("[MousseLive] audio engine restarted")
            } catch {
                print("[MousseLive] audio engine restart failed: \(error.localizedDescription)")
                stop()
                onFatalError(error.localizedDescription)
                return
            }
        }
        micLock.withLock {
            inputConverter = nil
            converterSourceFormat = nil
            isMicSending = true
        }
    }

    // MARK: - Capture Conversion

    private func handleCapturedBuffer(_ buffer: AVAudioPCMBuffer) {
        let chunkToSend: Data? = micLock.withLock {
            guard isMicSending else { return nil }

            let converter: AVAudioConverter
            if let existing = inputConverter, converterSourceFormat == buffer.format {
                converter = existing
            } else {
                guard let created = AVAudioConverter(from: buffer.format, to: targetInputFormat) else { return nil }
                inputConverter = created
                converterSourceFormat = buffer.format
                converter = created
            }

            let ratio = targetInputFormat.sampleRate / max(1, buffer.format.sampleRate)
            let frameCapacity = AVAudioFrameCount(ceil(Double(buffer.frameLength) * ratio)) + 16
            guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetInputFormat, frameCapacity: frameCapacity) else {
                return nil
            }

            var didProvideInput = false
            var conversionError: NSError?
            let status = converter.convert(to: outBuffer, error: &conversionError) { _, outStatus in
                if didProvideInput {
                    outStatus.pointee = .noDataNow
                    return nil
                }
                didProvideInput = true
                outStatus.pointee = .haveData
                return buffer
            }

            if status == .error || conversionError != nil {
                print("[MousseLive] audio converter error: \(conversionError?.localizedDescription ?? "status=\(status.rawValue)")")
                inputConverter = nil
                converterSourceFormat = nil
                return nil
            }

            guard outBuffer.frameLength > 0,
                  let channelData = outBuffer.int16ChannelData?[0]
            else {
                return nil
            }

            pendingMicPCM.append(UnsafeBufferPointer(start: channelData, count: Int(outBuffer.frameLength)))

            guard pendingMicPCM.count >= micChunkBytes else {
                return nil
            }

            let chunk = pendingMicPCM
            pendingMicPCM.removeAll(keepingCapacity: true)
            return chunk
        }

        if let chunkToSend {
            onMicChunk(chunkToSend)
        }
    }
}
