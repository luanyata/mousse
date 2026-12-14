//
//  MousseFaceView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import SwiftUI

/// Expressive eyes, mouth, and blushing cheeks positioned cleanly above the glass rim.
struct MousseFaceView: View {
    let mood: MousseMood
    let flavor: MousseFlavor
    let time: Double
    let blinkProgress: CGFloat
    let gaze: CGSize

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 20) {
                eyeView(isLeft: true)
                eyeView(isLeft: false)
            }
            .offset(x: gaze.width * 0.5, y: gaze.height * 0.4)

            mouthView
        }
        .overlay {
            HStack(spacing: 50) {
                cheekView
                cheekView
            }
            .offset(y: 10)
        }
        .offset(y: -8)
    }

    private var cheekView: some View {
        let cheekColor: Color = flavor == .chocolate
            ? Color(red: 1.0, green: 0.56, blue: 0.56)
            : Color(red: 1.0, green: 0.42, blue: 0.58)

        return Ellipse()
            .fill(cheekColor)
            .frame(width: 13, height: 7.5)
            .opacity(mood == .happy ? 0.70 : (mood == .sleepy ? 0.25 : 0.42))
            .blur(radius: 1.2)
    }

    @ViewBuilder
    private func eyeView(isLeft: Bool) -> some View {
        let ink = flavor.faceInkColor

        switch mood {
        case .happy:
            HappyEyeArc()
                .stroke(ink, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                .frame(width: 15, height: 9)

        case .sleepy:
            SleepyEyeArc()
                .stroke(ink, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                .frame(width: 14, height: 7.5)

        default:
            let eyeHeight: CGFloat = mood == .listening ? 17 : 15.5
            let eyeWidth: CGFloat = mood == .listening ? 13 : 12
            let openScale = max(0.08, 1.0 - blinkProgress)

            ZStack {
                Capsule()
                    .fill(ink)
                    .frame(width: eyeWidth, height: eyeHeight)

                Circle()
                    .fill(.white)
                    .frame(width: 4.6, height: 4.6)
                    .offset(
                        x: (isLeft ? -2.0 : -1.6) + gaze.width * 0.25,
                        y: -3.2 + gaze.height * 0.25
                    )

                if mood == .listening {
                    Circle()
                        .fill(.white.opacity(0.85))
                        .frame(width: 2.3, height: 2.3)
                        .offset(x: 2.2, y: 2.8)
                }
            }
            .scaleEffect(x: 1.0, y: openScale, anchor: .center)
        }
    }

    @ViewBuilder
    private var mouthView: some View {
        let ink = flavor.faceInkColor

        switch mood {
        case .idle:
            SmileMouthShape()
                .stroke(ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .frame(width: 15, height: 6.5)

        case .listening:
            let pulse = 1.0 + 0.14 * sin(time * 7.0)
            Capsule()
                .fill(ink)
                .frame(width: 7.5, height: 9)
                .scaleEffect(pulse)

        case .thinking:
            Capsule()
                .fill(ink)
                .frame(width: 10, height: 2.6)
                .rotationEffect(.degrees(-8))
                .offset(x: 3)

        case .speaking:
            let openHeight = 3.8 + 6.5 * abs(sin(time * 11.0))
            Capsule()
                .fill(ink)
                .frame(width: 12, height: openHeight)

        case .happy:
            HappyOpenMouthShape()
                .fill(ink)
                .frame(width: 16, height: 10)
                .overlay(
                    Ellipse()
                        .fill(Color(red: 1.0, green: 0.48, blue: 0.60))
                        .frame(width: 8, height: 4.5)
                        .offset(y: 2.2)
                )
                .clipShape(HappyOpenMouthShape())

        case .sleepy:
            let yawn = 2.8 + 1.4 * sin(time * 1.4)
            Ellipse()
                .fill(ink)
                .frame(width: 5.5, height: yawn)
        }
    }
}
