//
//  FlavorPickerView.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import SwiftUI

/// Sheet for selecting the Mousse mascot's dessert flavor.
struct FlavorPickerView: View {
    @Binding var selectedFlavor: MousseFlavor
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(MousseFlavor.allCases) { flavor in
                    let isSelected = flavor == selectedFlavor

                    Button {
                        selectedFlavor = flavor
                        dismiss()
                    } label: {
                        HStack(spacing: 10) {
                            MousseCreatureView(
                                mood: isSelected ? .happy : .idle,
                                flavor: flavor,
                                showsEffects: false
                            )
                            .scaleEffect(0.34)
                            .offset(y: -1)
                            .frame(width: 44, height: 44)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(flavor.displayName)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.primary)

                                Text(flavor.tagline)
                                    .font(.system(size: 11, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 15))
                                    .foregroundStyle(flavor.accentColor)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(flavor.bodyBottomColor.opacity(isSelected ? 0.28 : 0.12))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(
                                    isSelected ? flavor.accentColor : .white.opacity(0.10),
                                    lineWidth: isSelected ? 1.5 : 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 8)
        }
        .navigationTitle("Sabor")
    }
}

#Preview {
    NavigationStack {
        FlavorPickerView(selectedFlavor: .constant(.passionFruit))
    }
}
