//
//  MousseGlassView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import SwiftUI

/// Back rim, stem, and base of the dessert glass coupe rendered behind the mousse.
struct MousseGlassBackLayer: View {
    var body: some View {
        ZStack {
            // Subtle shadow beneath the glass base
            Ellipse()
                .fill(.black.opacity(0.35))
                .frame(width: 68, height: 12)
                .blur(radius: 3)
                .offset(y: 55)

            // Glass foot / base
            GlassFootShape()
                .fill(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.38),
                            .white.opacity(0.14),
                            .white.opacity(0.30)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .overlay(
                    GlassFootShape()
                        .stroke(.white.opacity(0.45), lineWidth: 1)
                )
                .frame(width: 64, height: 14)
                .offset(y: 47)

            // Glass stem
            GlassStemShape()
                .fill(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.42),
                            .white.opacity(0.14),
                            .white.opacity(0.34)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .overlay(
                    GlassStemShape()
                        .stroke(.white.opacity(0.35), lineWidth: 0.9)
                )
                .frame(width: 24, height: 22)
                .offset(y: 34)

            // Back rim arc behind the mousse (3D perspective)
            GlassBackRimArc()
                .stroke(.white.opacity(0.28), lineWidth: 1.5)
                .frame(width: 112, height: 14)
                .offset(y: -11)

            // Inner back glass bowl tint
            GlassBowlShape()
                .fill(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.14),
                            .white.opacity(0.05)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 114, height: 44)
                .offset(y: 12)
        }
    }
}

/// Translucent front glass bowl and specular rim rendered in front of the lower mousse.
struct MousseGlassFrontLayer: View {
    var body: some View {
        ZStack {
            // Sheer translucent glass wall over the lower half of the mousse
            GlassBowlShape()
                .fill(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.04),
                            .white.opacity(0.16),
                            .white.opacity(0.26)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 114, height: 44)
                .overlay(
                    // Left curved glass reflection highlight
                    GlassHighlightStreak()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    .white.opacity(0.60),
                                    .white.opacity(0.10)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            style: StrokeStyle(lineWidth: 3.0, lineCap: .round)
                        )
                        .frame(width: 26, height: 30)
                        .offset(x: -34, y: 1)
                )
                .overlay(
                    // Right subtle rim reflection
                    GlassHighlightStreak()
                        .stroke(.white.opacity(0.26), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                        .scaleEffect(x: -1, y: 1)
                        .frame(width: 24, height: 24)
                        .offset(x: 36, y: 2)
                )
                .overlay(
                    GlassBowlShape()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    .white.opacity(0.45),
                                    .white.opacity(0.22),
                                    .white.opacity(0.50)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            lineWidth: 1.4
                        )
                )
                .offset(y: 12)

            // Crisp front lip of the taça curving below the mascot's mouth
            GlassFrontRimArc()
                .stroke(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.45),
                            .white.opacity(0.80),
                            .white.opacity(0.45)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                )
                .frame(width: 114, height: 12)
                .offset(y: -4)
        }
        .allowsHitTesting(false)
    }
}
