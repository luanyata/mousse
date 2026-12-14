//
//  MousseCreatureView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import SwiftUI

/// Animated vector mascot for Mousse nestled inside a glass dessert coupe (taça).
/// Combines dessert-inspired flavor visuals with organic mood animations.
struct MousseCreatureView: View {
    let mood: MousseMood
    var flavor: MousseFlavor = .lime
    var bounceCount: Int = 0
    var showsEffects: Bool = true
    var interactionGaze: CGSize = .zero
    var dragOffset: CGSize = .zero
    var motionTilt: CGSize = .zero

    @State private var isSquishing = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let breath = sin(time * breathSpeed)
            let floatOffset = CGFloat(breath) * breathAmplitude
            let dragSquish = min(0.08, abs(dragOffset.width) * 0.0012 + abs(dragOffset.height) * 0.0012)
            let scaleX = 1.0 + CGFloat(breath) * 0.025 + (isSquishing ? 0.11 : 0.0) + dragSquish
            let scaleY = 1.0 - CGFloat(breath) * 0.025 - (isSquishing ? 0.11 : 0.0) - dragSquish * 0.75
            let blinkProgress = computeBlinkProgress(at: time)
            let gaze = computeGazeOffset(at: time)
            let glassTilt = tiltAngle(at: time) * 0.35 + Double(motionTilt.width) * 2.5 + Double(dragOffset.width) * 0.08

            ZStack {
                if showsEffects {
                    MousseAmbientAuraView(mood: mood, flavor: flavor, time: time)
                    MousseMoodBackdropEffectsView(mood: mood, time: time)
                }

                // Taça + Mousse layered in 3D perspective
                ZStack {
                    MousseGlassBackLayer()

                    // Squishy Mousse creature wobbling inside the bowl
                    ZStack {
                        mousseBody(time: time)

                        MousseFaceView(
                            mood: mood,
                            flavor: flavor,
                            time: time,
                            blinkProgress: blinkProgress,
                            gaze: gaze
                        )
                    }
                    .scaleEffect(x: scaleX, y: scaleY, anchor: .bottom)
                    .offset(
                        x: motionTilt.width * 6.5 + dragOffset.width * 0.16,
                        y: -12 + floatOffset * 0.55 + (isSquishing ? 4 : 0) + motionTilt.height * 2.5 + dragOffset.height * 0.10
                    )
                    .rotationEffect(.degrees(tiltAngle(at: time) * 0.65 + Double(motionTilt.width) * 7.0 + Double(dragOffset.width) * 0.14))

                    MousseGlassFrontLayer()
                }
                .offset(
                    x: dragOffset.width * 0.07,
                    y: floatOffset * 0.45 + (isSquishing ? 3 : 0) + dragOffset.height * 0.05
                )
                .rotationEffect(.degrees(glassTilt))

                if showsEffects {
                    MousseMoodForegroundEffectsView(mood: mood, time: time)
                }
            }
        }
        .onChange(of: bounceCount) {
            triggerSquishBounce()
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.72), value: mood)
        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: flavor)
        .animation(.interactiveSpring(response: 0.25, dampingFraction: 0.65), value: dragOffset)
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: interactionGaze)
    }

    // MARK: - Body & Glaze

    private func mousseBody(time: Double) -> some View {
        let wobble = sin(time * 2.1) * 1.4

        return ZStack {
            // Fluffy whipped cream / mousse swirl on top
            ZStack {
                MousseSwirlShape()
                    .fill(
                        LinearGradient(
                            colors: [.white, flavor.swirlColor],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 32, height: 21)
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)

                MousseCrownAccentView(flavor: flavor)
            }
            .offset(x: wobble * 0.4, y: -44)
            .rotationEffect(.degrees(wobble * 2.2))

            // Main creamy mousse filling that sits snugly inside the taça
            MousseCupBlobShape()
                .fill(
                    LinearGradient(
                        colors: [flavor.bodyTopColor, flavor.bodyBottomColor],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 106, height: 82)
                .overlay(alignment: .top) {
                    MousseGlazeShape()
                        .fill(
                            LinearGradient(
                                colors: [flavor.glazeColor, flavor.glazeColor.opacity(0.88)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 106, height: 34)
                }
                .overlay {
                    MousseToppingsView(flavor: flavor)
                }
                .overlay {
                    Ellipse()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.46), .white.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 50, height: 15)
                        .offset(x: -14, y: -25)
                        .rotationEffect(.degrees(-8))
                }
                .clipShape(MousseCupBlobShape())
                .overlay {
                    MousseCupBlobShape()
                        .stroke(.white.opacity(0.24), lineWidth: 1.2)
                }
        }
    }

    // MARK: - Organic Motion Math

    private var breathSpeed: Double {
        switch mood {
        case .sleepy:
            return 1.4
        case .happy, .speaking:
            return 4.2
        case .listening:
            return 3.0
        default:
            return 2.2
        }
    }

    private var breathAmplitude: CGFloat {
        switch mood {
        case .sleepy:
            return 1.8
        case .happy:
            return 4.5
        default:
            return 3.0
        }
    }

    private func tiltAngle(at time: Double) -> Double {
        switch mood {
        case .listening:
            return -4.5 + sin(time * 2.5) * 1.5
        case .happy:
            return sin(time * 6.0) * 4.5
        case .thinking:
            return 3.5 + sin(time * 1.5) * 1.5
        default:
            return sin(time * 1.3) * 1.8
        }
    }

    private func computeBlinkProgress(at time: Double) -> CGFloat {
        let cycle = time.truncatingRemainder(dividingBy: 3.7)
        let blinkDuration = 0.16
        if cycle < blinkDuration {
            return CGFloat(sin((cycle / blinkDuration) * .pi))
        }
        return 0
    }

    private func computeGazeOffset(at time: Double) -> CGSize {
        if interactionGaze != .zero {
            return CGSize(
                width: max(-1.0, min(1.0, interactionGaze.width)) * 6.5,
                height: max(-1.0, min(1.0, interactionGaze.height)) * 4.5
            )
        }

        let tiltGazeX = motionTilt.width * 2.5
        let tiltGazeY = motionTilt.height * 1.5

        switch mood {
        case .thinking:
            return CGSize(
                width: CGFloat(sin(time * 1.8)) * 4.0 + 2.0 + tiltGazeX,
                height: -4.0 + tiltGazeY
            )
        case .listening:
            return CGSize(width: tiltGazeX, height: -1.5 + tiltGazeY)
        case .idle:
            let wave = sin(time * 0.7) * cos(time * 0.31)
            return CGSize(
                width: CGFloat(wave) * 4.5 + tiltGazeX,
                height: CGFloat(sin(time * 0.45)) * 1.5 + tiltGazeY
            )
        default:
            return CGSize(width: tiltGazeX, height: tiltGazeY)
        }
    }

    private func triggerSquishBounce() {
        withAnimation(.spring(response: 0.16, dampingFraction: 0.45)) {
            isSquishing = true
        }
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            withAnimation(.spring(response: 0.38, dampingFraction: 0.5)) {
                isSquishing = false
            }
        }
    }
}

#Preview {
    MousseCreatureView(mood: .idle, flavor: .strawberry)
}
