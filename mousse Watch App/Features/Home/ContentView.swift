//
//  ContentView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import SwiftUI

struct ContentView: View {
    @AppStorage("selectedMousseFlavor") private var selectedFlavorRawValue: String = MousseFlavor.lime.rawValue
    @Environment(\.scenePhase) private var scenePhase

    @State private var viewModel: MousseSessionViewModel
    @State private var motionObserver = MotionTiltObserver()

    @State private var creatureAreaSize: CGSize = CGSize(width: 180, height: 150)
    @State private var interactionGaze: CGSize = .zero
    @State private var dragOffset: CGSize = .zero
    @State private var lastRubLocation: CGPoint?
    @State private var accumulatedRubDistance: CGFloat = 0
    @State private var gazeResetTask: Task<Void, Never>?
    @State private var isShowingFlavorPicker = false

    init(previewShowFlavorBanner: Bool = false, previewReplyText: String? = nil) {
        _viewModel = State(
            initialValue: MousseSessionViewModel(
                previewShowFlavorBanner: previewShowFlavorBanner,
                previewReplyText: previewReplyText
            )
        )
    }

    private var selectedFlavor: MousseFlavor {
        MousseFlavor(rawValue: selectedFlavorRawValue) ?? .lime
    }

    private var creatureScale: CGFloat {
        // Adapts smoothly from 40/42mm up to 46/49mm Apple Watches
        let widthBased = creatureAreaSize.width / 164.0
        return min(1.20, max(1.06, widthBased))
    }

    private var backgroundTintColor: Color {
        viewModel.mood == .idle ? selectedFlavor.bodyBottomColor : viewModel.mood.secondaryColor
    }

    private var flavorBinding: Binding<MousseFlavor> {
        Binding(
            get: { selectedFlavor },
            set: { selectedFlavorRawValue = $0.rawValue }
        )
    }

    var body: some View {
        ZStack {
            // Subtle background tint blending the chosen mousse flavor and current mood
            RadialGradient(
                colors: [
                    backgroundTintColor.opacity(0.28),
                    Color.black
                ],
                center: .center,
                startRadius: 10,
                endRadius: 140
            )
            .ignoresSafeArea()

            // Hands-free Double Tap (thumb + index finger) voice trigger,
            // kept invisible behind the gesture surface so the UI stays clutter-free.
            Button {
                viewModel.toggleHandsFreeVoice()
            } label: {
                Color.clear
                    .frame(width: 1, height: 1)
            }
            .buttonStyle(.plain)
            .handGestureShortcut(.primaryAction)
            .accessibilityLabel("Alternar comando de voz com dois toques")

            MousseCreatureView(
                mood: viewModel.mood,
                flavor: selectedFlavor,
                bounceCount: viewModel.bounceCount,
                interactionGaze: interactionGaze,
                dragOffset: dragOffset,
                motionTilt: motionObserver.tilt
            )
            .scaleEffect(creatureScale)
            .offset(y: -16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { newSize in
                creatureAreaSize = newSize
            }
            .onTapGesture(coordinateSpace: .local) { location in
                updateGaze(from: location)
                scheduleGazeReset(after: .seconds(1.6))
                viewModel.handleSpatialTap()
            }
            .onLongPressGesture(
                minimumDuration: 0.30,
                maximumDistance: 12,
                pressing: { isPressing in
                    viewModel.handlePressToTalk(isPressing: isPressing)
                },
                perform: {}
            )
            .simultaneousGesture(cafuneAndSwipeGesture)
            .padding(.horizontal, 10)

            VStack {
                Spacer()
                MousseBottomPillView(
                    mood: viewModel.mood,
                    selectedFlavor: selectedFlavor,
                    isShowingFlavorBanner: viewModel.isShowingFlavorBanner,
                    isShowingMoodBanner: viewModel.isShowingMoodBanner,
                    replyText: viewModel.replyText,
                    noticeText: viewModel.noticeText,
                    onOpenFlavorPicker: {
                        viewModel.prepareForFlavorPicker()
                        isShowingFlavorPicker = true
                    },
                    onDismissReply: {
                        viewModel.dismissReply()
                    }
                )
                .padding(.bottom, 10)
            }
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .focusable()
        .digitalCrownRotation(
            detent: $viewModel.crownMoodIndex,
            from: 0,
            through: MousseMood.allCases.count - 1,
            by: 1,
            sensitivity: .medium,
            isContinuous: true,
            isHapticFeedbackEnabled: true
        )
        .onChange(of: viewModel.crownMoodIndex) { _, newIndex in
            viewModel.handleCrownChange(to: newIndex)
        }
        .onChange(of: selectedFlavorRawValue) {
            viewModel.celebrateNewFlavor()
        }
        .onChange(of: motionObserver.shakeToken) {
            viewModel.handleShakeReaction()
        }
        .onAppear {
            if scenePhase == .active {
                motionObserver.start()
            }
        }
        .onDisappear {
            motionObserver.stop()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                motionObserver.start()
            case .inactive:
                motionObserver.stop()
            case .background:
                motionObserver.stop()
                viewModel.handleBackgrounded()
            @unknown default:
                motionObserver.stop()
            }
        }
        .sheet(isPresented: $isShowingFlavorPicker) {
            NavigationStack {
                FlavorPickerView(selectedFlavor: flavorBinding)
            }
        }
        .onChange(of: isShowingFlavorPicker) { _, isShowing in
            if !isShowing {
                viewModel.handleFlavorPickerDismissed()
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.8), trigger: viewModel.hapticTrigger)
        .sensoryFeedback(.selection, trigger: viewModel.rubHapticTrigger)
    }

    // MARK: - Drag (Cafuné & Flavor Swipe)

    private var cafuneAndSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 14, coordinateSpace: .local)
            .onChanged { value in
                viewModel.cancelPendingHoldActivation()
                guard !viewModel.isPressingToTalk else { return }

                // Follow finger with gaze and elastic mousse lean
                updateGaze(from: value.location)
                dragOffset = CGSize(
                    width: max(-45, min(45, value.translation.width * 0.45)),
                    height: max(-30, min(30, value.translation.height * 0.45))
                )

                // Accumulate movement to detect affectionate rubbing (cafuné)
                if let last = lastRubLocation {
                    let step = hypot(value.location.x - last.x, value.location.y - last.y)
                    accumulatedRubDistance += step
                    if accumulatedRubDistance > 26 {
                        accumulatedRubDistance = 0
                        viewModel.handleCafuneRub()
                    }
                }
                lastRubLocation = value.location
            }
            .onEnded { value in
                lastRubLocation = nil
                accumulatedRubDistance = 0
                dragOffset = .zero
                scheduleGazeReset(after: .milliseconds(900))

                guard !viewModel.isPressingToTalk else { return }

                let dx = value.translation.width
                let dy = value.translation.height
                let isHorizontalSwipe = abs(dx) > 48 && abs(dx) > abs(dy) * 1.35

                if isHorizontalSwipe {
                    cycleFlavor(step: dx < 0 ? 1 : -1)
                } else {
                    viewModel.handleCafuneEnded()
                }
            }
    }

    // MARK: - Local Gesture Helpers

    private func cycleFlavor(step: Int) {
        let flavors = MousseFlavor.allCases
        guard let currentIndex = flavors.firstIndex(of: selectedFlavor) else { return }
        let nextIndex = (currentIndex + step + flavors.count) % flavors.count
        selectedFlavorRawValue = flavors[nextIndex].rawValue
    }

    private func updateGaze(from location: CGPoint) {
        let halfW = max(1, creatureAreaSize.width * 0.5)
        let halfH = max(1, creatureAreaSize.height * 0.5)
        let nx = max(-1.0, min(1.0, (location.x - halfW) / halfW))
        let ny = max(-1.0, min(1.0, (location.y - halfH) / halfH))
        interactionGaze = CGSize(width: nx, height: ny)
    }

    private func scheduleGazeReset(after delay: Duration) {
        gazeResetTask?.cancel()
        gazeResetTask = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            interactionGaze = .zero
        }
    }
}

#Preview("Repouso") {
    ContentView()
}

#Preview("Com Balão") {
    ContentView(previewShowFlavorBanner: true)
}

#Preview("Respondendo") {
    ContentView(previewReplyText: "Hoje você tem Inglês às 7h e Academia às 17h15.")
}
