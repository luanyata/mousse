//
//  MousseToppingsView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import SwiftUI

/// Garnish perched on the whipped-cream swirl for each dessert flavor.
struct MousseCrownAccentView: View {
    let flavor: MousseFlavor

    var body: some View {
        switch flavor {
        case .lime:
            LimeSliceShape()
                .fill(Color(red: 0.32, green: 0.78, blue: 0.28))
                .overlay(
                    LimeSliceShape()
                        .stroke(Color(red: 0.90, green: 0.98, blue: 0.78), lineWidth: 1.5)
                )
                .frame(width: 15, height: 9)
                .rotationEffect(.degrees(22))
                .offset(x: 13, y: 2)

        case .strawberry:
            ZStack {
                StrawberryCapShape()
                    .fill(Color(red: 0.92, green: 0.16, blue: 0.34))
                    .frame(width: 12, height: 13)

                Capsule()
                    .fill(Color(red: 0.28, green: 0.74, blue: 0.32))
                    .frame(width: 8, height: 3)
                    .offset(y: -5.5)
            }
            .rotationEffect(.degrees(16))
            .offset(x: 12, y: 1)

        case .chocolate:
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.22, green: 0.10, blue: 0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(Color(red: 0.48, green: 0.28, blue: 0.16), lineWidth: 0.8)
                )
                .frame(width: 5.5, height: 14)
                .rotationEffect(.degrees(24))
                .offset(x: 12, y: -2)

        case .passionFruit:
            Ellipse()
                .fill(Color(red: 0.36, green: 0.74, blue: 0.30))
                .frame(width: 11, height: 6)
                .rotationEffect(.degrees(-24))
                .offset(x: 11, y: 2)
        }
    }
}

/// Sprinkles, zest flecks, or fruit seeds scattered across the mousse glaze.
struct MousseToppingsView: View {
    let flavor: MousseFlavor

    var body: some View {
        switch flavor {
        case .lime:
            ZStack {
                zestFleck(x: -24, y: -27, angle: 25)
                zestFleck(x: -7, y: -31, angle: -18)
                zestFleck(x: 15, y: -29, angle: 35)
                zestFleck(x: 26, y: -24, angle: -28)
            }

        case .chocolate:
            ZStack {
                sprinkle(x: -23, y: -26, angle: 28)
                sprinkle(x: -6, y: -30, angle: -15)
                sprinkle(x: 14, y: -28, angle: 42)
                sprinkle(x: 26, y: -24, angle: -24)
            }

        case .strawberry:
            ZStack {
                strawberrySeed(x: -25, y: -25, angle: 12)
                strawberrySeed(x: -9, y: -30, angle: -10)
                strawberrySeed(x: 12, y: -29, angle: 18)
                strawberrySeed(x: 24, y: -24, angle: -16)
            }

        case .passionFruit:
            ZStack {
                passionSeed(x: -23, y: -26, angle: 20)
                passionSeed(x: -6, y: -30, angle: -25)
                passionSeed(x: 12, y: -28, angle: 15)
                passionSeed(x: 24, y: -24, angle: -30)
                passionSeed(x: 2, y: -23, angle: 8)
            }
        }
    }

    private func zestFleck(x: CGFloat, y: CGFloat, angle: Double) -> some View {
        Capsule()
            .fill(Color(red: 0.22, green: 0.66, blue: 0.24))
            .frame(width: 6, height: 2.2)
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }

    private func sprinkle(x: CGFloat, y: CGFloat, angle: Double) -> some View {
        Capsule()
            .fill(Color(red: 0.90, green: 0.72, blue: 0.54))
            .frame(width: 6.5, height: 2.3)
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }

    private func strawberrySeed(x: CGFloat, y: CGFloat, angle: Double) -> some View {
        Ellipse()
            .fill(Color(red: 1.00, green: 0.88, blue: 0.64))
            .frame(width: 2.8, height: 4.2)
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }

    private func passionSeed(x: CGFloat, y: CGFloat, angle: Double) -> some View {
        Ellipse()
            .fill(Color(red: 0.18, green: 0.10, blue: 0.05))
            .overlay(
                Circle()
                    .fill(.white.opacity(0.45))
                    .frame(width: 1.4, height: 1.4)
                    .offset(x: -0.5, y: -0.7)
            )
            .frame(width: 4.2, height: 5.5)
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }
}
