//
//  MousseSessionViewModel.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import Observation
import SwiftUI

/// Manages Mousse's emotional state machine, transient banners/notices, haptics,
/// and real-time voice session lifecycle.
@Observable
@MainActor
final class MousseSessionViewModel {
    var mood: MousseMood = .idle
    var crownMoodIndex: Int = 0
    var bounceCount: Int = 0
    var hapticTrigger: Int = 0
    var rubHapticTrigger: Int = 0

    var isPressingToTalk = false
    var isLiveConversation = false
    var isShowingFlavorBanner: Bool
    var isShowingMoodBanner = false
    var replyText: String?
    var noticeText: String?

    @ObservationIgnored private let liveClient = MousseLiveClient()
    @ObservationIgnored private var moodTask: Task<Void, Never>?
    @ObservationIgnored private var holdActivationTask: Task<Void, Never>?
    @ObservationIgnored private var flavorBannerTask: Task<Void, Never>?
    @ObservationIgnored private var moodBannerTask: Task<Void, Never>?
    @ObservationIgnored private var voiceTask: Task<Void, Never>?
    @ObservationIgnored private var replyDismissTask: Task<Void, Never>?
    @ObservationIgnored private var listeningTimeoutTask: Task<Void, Never>?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?

    init(previewShowFlavorBanner: Bool = false, previewReplyText: String? = nil) {
        self.isShowingFlavorBanner = previewShowFlavorBanner
        self.replyText = previewReplyText
        if previewReplyText != nil {
            self.mood = .speaking
        }
    }

    var isVoiceBusy: Bool {
        isPressingToTalk || isLiveConversation || liveClient.isActive || mood == .listening || mood == .thinking || mood == .speaking
    }

    // MARK: - User Interactions

    func handleCrownChange(to newIndex: Int) {
        let moods = MousseMood.allCases
        guard moods.indices.contains(newIndex) else { return }
        let newMood = moods[newIndex]
        // `setMood` also moves the crown index; only react to real Digital Crown turns.
        guard newMood != mood else { return }
        moodTask?.cancel()
        cancelVoiceSession()
        mood = newMood
        bounceCount += 1
        showMoodBannerTemporarily(for: newMood)
    }

    func handleBackgrounded() {
        // Background audio (`UIBackgroundModes = ["audio"]`) keeps active Live sessions alive when the wrist drops.
        if !liveClient.isActive {
            cancelVoiceSession()
        }
    }

    func handleSpatialTap() {
        if isLiveConversation || liveClient.isActive {
            cancelVoiceSession()
        } else if replyText != nil || mood == .speaking {
            dismissReply()
        } else {
            petMousse()
        }
    }

    func handlePressToTalk(isPressing: Bool) {
        if isPressing {
            guard !isPressingToTalk, !isLiveConversation, holdActivationTask == nil else { return }
            // Brief delay prevents quick taps or swipes from flashing `.listening`
            holdActivationTask = Task {
                try? await Task.sleep(for: .milliseconds(280))
                guard !Task.isCancelled else { return }
                holdActivationTask = nil
                isPressingToTalk = true
                isLiveConversation = true
                startLiveSession()
            }
        } else {
            holdActivationTask?.cancel()
            holdActivationTask = nil
            isPressingToTalk = false
        }
    }

    func cancelPendingHoldActivation() {
        holdActivationTask?.cancel()
        holdActivationTask = nil
    }

    func toggleHandsFreeVoice() {
        hapticTrigger += 1
        bounceCount += 1

        if isLiveConversation || liveClient.isActive {
            cancelVoiceSession()
        } else {
            isLiveConversation = true
            isPressingToTalk = false
            startLiveSession()
        }
    }

    func handleCafuneRub() {
        rubHapticTrigger += 1
        if !isVoiceBusy && mood != .happy {
            moodTask?.cancel()
            setMood(.happy)
        }
    }

    func handleCafuneEnded() {
        if !isVoiceBusy && mood == .happy {
            scheduleIdleReturn(after: .seconds(1.5))
        }
    }

    func handleShakeReaction() {
        guard !isVoiceBusy else { return }
        moodTask?.cancel()
        hapticTrigger += 1
        bounceCount += 1
        setMood(.happy)
        scheduleIdleReturn(after: .seconds(2.0))
    }

    func celebrateNewFlavor() {
        hapticTrigger += 1
        bounceCount += 1
        showFlavorBannerTemporarily()
        guard !isVoiceBusy else { return }
        moodTask?.cancel()
        setMood(.happy)
        scheduleIdleReturn(after: .seconds(1.8))
    }

    func prepareForFlavorPicker() {
        flavorBannerTask?.cancel()
    }

    func handleFlavorPickerDismissed() {
        if isShowingFlavorBanner {
            showFlavorBannerTemporarily()
        }
    }

    func dismissReply() {
        voiceTask?.cancel()
        moodTask?.cancel()
        replyDismissTask?.cancel()
        listeningTimeoutTask?.cancel()
        liveClient.stop()
        isPressingToTalk = false
        isLiveConversation = false
        withAnimation(.easeOut(duration: 0.2)) {
            replyText = nil
        }
        setMood(.idle)
    }

    func cancelVoiceSession() {
        holdActivationTask?.cancel()
        holdActivationTask = nil
        voiceTask?.cancel()
        voiceTask = nil
        replyDismissTask?.cancel()
        replyDismissTask = nil
        listeningTimeoutTask?.cancel()
        listeningTimeoutTask = nil
        liveClient.stop()
        isPressingToTalk = false
        isLiveConversation = false
        withAnimation(.easeOut(duration: 0.2)) {
            replyText = nil
        }
        if mood == .listening || mood == .thinking || mood == .speaking {
            setMood(.idle)
        }
    }

    // MARK: - Live Voice Pipeline

    private func startLiveSession() {
        moodTask?.cancel()
        voiceTask?.cancel()
        noticeTask?.cancel()
        replyDismissTask?.cancel()
        listeningTimeoutTask?.cancel()
        liveClient.stop()
        withAnimation(.easeOut(duration: 0.18)) {
            replyText = nil
            noticeText = nil
        }

        voiceTask = Task {
            let granted = await liveClient.requestPermission()
            guard !Task.isCancelled, isLiveConversation else { return }

            guard granted else {
                isPressingToTalk = false
                isLiveConversation = false
                setMood(.sleepy)
                showNotice("Permita o microfone")
                scheduleIdleReturn(after: .seconds(2.5))
                return
            }

            hapticTrigger += 1
            bounceCount += 1
            setMood(.listening)
            scheduleListeningTimeout()

            liveClient.start(autoReconnect: true) { event in
                self.handleLiveEvent(event)
            }
        }
    }

    private func handleLiveEvent(_ event: MousseLiveEvent) {
        switch event {
        case .connected, .ready:
            break

        case .mood(let rawMood):
            let nextMood = MousseMood(rawValue: rawMood) ?? .speaking
            replyDismissTask?.cancel()
            if nextMood == .listening && isLiveConversation {
                scheduleListeningTimeout()
            } else {
                listeningTimeoutTask?.cancel()
            }
            if nextMood == .speaking {
                replyText = nil
                hapticTrigger += 1
                bounceCount += 1
            }
            setMood(nextMood)

        case .transcriptDelta(let delta):
            replyDismissTask?.cancel()
            listeningTimeoutTask?.cancel()
            let combined = (replyText ?? "") + delta
            let normalized = String(combined.drop(while: \.isWhitespace))
            if !normalized.isEmpty {
                replyText = normalized
            }

        case .interrupted:
            replyDismissTask?.cancel()
            withAnimation(.easeOut(duration: 0.15)) {
                replyText = nil
            }
            setMood(.listening)
            if isLiveConversation {
                scheduleListeningTimeout()
            }

        case .turnAudioDrained(let nextMoodRaw):
            let semanticMood = MousseMood(rawValue: nextMoodRaw)
            replyDismissTask?.cancel()

            if isLiveConversation {
                let targetMood: MousseMood = (semanticMood == .happy) ? .happy : .listening
                setMood(targetMood)
                scheduleListeningTimeout()
                replyDismissTask = Task {
                    try? await Task.sleep(for: .seconds(1.4))
                    guard !Task.isCancelled, isLiveConversation else { return }
                    if mood == .happy {
                        setMood(.listening)
                    }
                    try? await Task.sleep(for: .seconds(1.2))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.25)) {
                        replyText = nil
                    }
                }
            } else {
                listeningTimeoutTask?.cancel()
                liveClient.stop()
                let restingMood: MousseMood
                if let semanticMood, semanticMood != .speaking, semanticMood != .listening, semanticMood != .thinking {
                    restingMood = semanticMood
                } else {
                    restingMood = .idle
                }
                setMood(restingMood)
                replyDismissTask = Task {
                    try? await Task.sleep(for: .seconds(2.4))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.25)) {
                        replyText = nil
                    }
                    if !liveClient.isActive, mood != .idle {
                        setMood(.idle)
                    }
                }
            }

        case .failure(let failure):
            listeningTimeoutTask?.cancel()
            liveClient.stop()
            isPressingToTalk = false
            isLiveConversation = false
            replyDismissTask?.cancel()
            replyText = nil
            setMood(.sleepy)
            showNotice(failure.userMessage)
            scheduleIdleReturn(after: .seconds(2.5))

        case .closed:
            listeningTimeoutTask?.cancel()
            liveClient.stop()
            isPressingToTalk = false
            isLiveConversation = false
            if mood == .listening || mood == .thinking || mood == .speaking {
                setMood(.idle)
            }
        }
    }

    // MARK: - Banners, Notices & Timers

    private func petMousse() {
        moodTask?.cancel()
        hapticTrigger += 1
        bounceCount += 1
        setMood(.happy)
        scheduleIdleReturn(after: .seconds(2.2))
    }

    private func showFlavorBannerTemporarily() {
        flavorBannerTask?.cancel()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            isShowingFlavorBanner = true
        }
        flavorBannerTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.28)) {
                isShowingFlavorBanner = false
            }
        }
    }

    private func showMoodBannerTemporarily(for newMood: MousseMood) {
        moodBannerTask?.cancel()
        guard newMood != .idle else {
            withAnimation(.easeOut(duration: 0.2)) {
                isShowingMoodBanner = false
            }
            return
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            isShowingMoodBanner = true
        }
        moodBannerTask = Task {
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.28)) {
                isShowingMoodBanner = false
            }
        }
    }

    private func showNotice(_ message: String) {
        noticeTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
            noticeText = message
        }
        noticeTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                noticeText = nil
            }
        }
    }

    private func scheduleListeningTimeout(after delay: Duration = .seconds(25)) {
        listeningTimeoutTask?.cancel()
        listeningTimeoutTask = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, isLiveConversation, mood == .listening else { return }
            print("[MousseLive] hands-free listening idle timeout, closing session")
            cancelVoiceSession()
        }
    }

    private func scheduleIdleReturn(after delay: Duration) {
        moodTask = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            setMood(.idle)
        }
    }

    private func setMood(_ newMood: MousseMood) {
        mood = newMood
        if let index = MousseMood.allCases.firstIndex(of: newMood) {
            crownMoodIndex = index
        }
    }
}
