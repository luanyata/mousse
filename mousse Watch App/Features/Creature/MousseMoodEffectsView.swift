//
//  MousseMoodEffectsView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import SwiftUI

/// Soft pulsing glow behind the mascot tinted by flavor and mood.
struct MousseAmbientAuraView: View {
    let mood: MousseMood
    let flavor: MousseFlavor
    let time: Double

    var body: some View {
        let pulse = 0.85 + 0.15 * sin(time * (mood == .speaking ? 6.0 : 2.2))
        let auraPrimary = mood == .idle ? flavor.accentColor : mood.primaryColor

        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        auraPrimary.opacity(0.42),
                        flavor.bodyBottomColor.opacity(0.18),
                        .clear
                    ],
                    center: .center,
                    startRadius: 12,
                    endRadius: 84
                )
            )
            .frame(width: 160, height: 160)
            .scaleEffect(pulse)
            .blur(radius: 6)
    }
}

/// Expanding rings behind the mascot during active voice moods (`listening` / `speaking`).
struct MousseMoodBackdropEffectsView: View {
    let mood: MousseMood
    let time: Double

    var body: some View {
        if mood == .listening {
            ForEach(0..<2, id: \.self) { index in
                let phase = (time * 0.9 + Double(index) * 0.5).truncatingRemainder(dividingBy: 1.0)
                Circle()
                    .stroke(mood.primaryColor.opacity((1.0 - phase) * 0.6), lineWidth: 2)
                    .frame(width: 108 + CGFloat(phase) * 46, height: 108 + CGFloat(phase) * 46)
            }
        } else if mood == .speaking {
            let ringScale = 1.0 + 0.08 * abs(sin(time * 9.0))
            Circle()
                .stroke(mood.primaryColor.opacity(0.5), lineWidth: 2.5)
                .frame(width: 126, height: 126)
                .scaleEffect(ringScale)
        }
    }
}

/// Floating foreground icons (thinking dots, happy hearts/sparkles, sleepy Zs).
struct MousseMoodForegroundEffectsView: View {
    let mood: MousseMood
    let time: Double

    var body: some View {
        switch mood {
        case .thinking:
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    let bounce = sin(time * 5.2 - Double(index) * 0.7)
                    Circle()
                        .fill(.white.opacity(0.92))
                        .frame(width: 5.5, height: 5.5)
                        .offset(y: CGFloat(bounce) * 3.5)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial, in: Capsule())
            .offset(x: 42, y: -52)

        case .happy:
            ForEach(0..<3, id: \.self) { index in
                let cycle = (time * 0.8 + Double(index) * 0.33).truncatingRemainder(dividingBy: 1.0)
                let xPositions: [CGFloat] = [-46, 48, 0]
                Image(systemName: index == 1 ? "heart.fill" : "sparkle")
                    .font(.system(size: index == 2 ? 11 : 12, weight: .bold))
                    .foregroundStyle(index == 1 ? Color.pink : Color.yellow)
                    .opacity(sin(cycle * .pi))
                    .offset(
                        x: xPositions[index] + CGFloat(sin(time * 3.0 + Double(index))) * 4,
                        y: -44 - CGFloat(cycle) * 26
                    )
            }

        case .sleepy:
            ForEach(0..<2, id: \.self) { index in
                let cycle = (time * 0.38 + Double(index) * 0.5).truncatingRemainder(dividingBy: 1.0)
                Text("Z")
                    .font(.system(size: index == 0 ? 11 : 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85 * sin(cycle * .pi)))
                    .offset(
                        x: 34 + CGFloat(cycle) * 14,
                        y: -40 - CGFloat(cycle) * 24
                    )
            }

        default:
            EmptyView()
        }
    }
}
