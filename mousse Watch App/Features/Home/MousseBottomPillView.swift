//
//  MousseBottomPillView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import SwiftUI

/// Transient bottom status/reply pill displayed beneath the Mousse mascot.
struct MousseBottomPillView: View {
    let mood: MousseMood
    let selectedFlavor: MousseFlavor
    let isShowingFlavorBanner: Bool
    let isShowingMoodBanner: Bool
    let replyText: String?
    let noticeText: String?
    let onOpenFlavorPicker: () -> Void
    let onDismissReply: () -> Void

    private var shouldShowVoiceMood: Bool {
        mood == .listening || mood == .thinking || mood == .speaking
    }

    var body: some View {
        if isShowingFlavorBanner {
            Button(action: onOpenFlavorPicker) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [selectedFlavor.bodyTopColor, selectedFlavor.bodyBottomColor],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 11, height: 11)
                        .overlay(
                            Circle()
                                .stroke(.white.opacity(0.65), lineWidth: 0.8)
                        )

                    Text(selectedFlavor.displayName)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .frame(height: 26)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(selectedFlavor.accentColor.opacity(0.28)).interactive(), in: .capsule)
            .transition(Self.capsuleTransition)
            .accessibilityLabel("Sabor \(selectedFlavor.displayName). Toque para abrir lista de sabores")
        } else if let replyText {
            Button(action: onDismissReply) {
                Text(replyText)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(mood.primaryColor.opacity(0.24)).interactive(), in: .rect(cornerRadius: 14))
            .padding(.horizontal, 10)
            .transition(.opacity.combined(with: .scale(scale: 0.94)).combined(with: .move(edge: .bottom)))
            .accessibilityLabel("Resposta do Mousse: \(replyText). Toque para fechar")
        } else if let noticeText {
            StatusCapsulePill(
                symbolName: "exclamationmark.circle.fill",
                text: noticeText,
                tint: mood.primaryColor,
                fontSize: 11.5,
                minimumScaleFactor: 0.8
            )
            .padding(.horizontal, 10)
            .transition(Self.capsuleTransition)
        } else if shouldShowVoiceMood || isShowingMoodBanner {
            StatusCapsulePill(
                symbolName: mood.symbolName,
                text: mood.displayName,
                tint: mood.primaryColor
            )
            .transition(Self.capsuleTransition)
        }
    }

    private static let capsuleTransition: AnyTransition =
        .opacity.combined(with: .scale(scale: 0.9)).combined(with: .move(edge: .bottom))
}

private struct StatusCapsulePill: View {
    let symbolName: String
    let text: String
    let tint: Color
    var fontSize: CGFloat = 12
    var minimumScaleFactor: CGFloat = 1.0

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbolName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)

            Text(text)
                .font(.system(size: fontSize, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(minimumScaleFactor)
        }
        .padding(.horizontal, 12)
        .frame(height: 26)
        .glassEffect(.regular.tint(tint.opacity(0.24)), in: .capsule)
    }
}
