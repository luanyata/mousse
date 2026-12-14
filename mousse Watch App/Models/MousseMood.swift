//
//  MousseMood.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import SwiftUI

/// Represents the emotional and operational state of the Mousse mascot.
/// Future Gemini API turns will drive `.listening`, `.thinking`, and `.speaking` directly.
enum MousseMood: String, CaseIterable, Identifiable, Hashable {
    case idle
    case listening
    case thinking
    case speaking
    case happy
    case sleepy

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .idle:
            return "Tranquilo"
        case .listening:
            return "Ouvindo..."
        case .thinking:
            return "Pensando..."
        case .speaking:
            return "Falando"
        case .happy:
            return "Feliz!"
        case .sleepy:
            return "Com sono"
        }
    }

    var primaryColor: Color {
        switch self {
        case .idle:
            return Color(red: 0.45, green: 0.78, blue: 0.98)
        case .listening:
            return Color(red: 0.24, green: 0.92, blue: 0.86)
        case .thinking:
            return Color(red: 0.68, green: 0.56, blue: 1.00)
        case .speaking:
            return Color(red: 1.00, green: 0.62, blue: 0.38)
        case .happy:
            return Color(red: 1.00, green: 0.55, blue: 0.74)
        case .sleepy:
            return Color(red: 0.52, green: 0.58, blue: 0.88)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .idle:
            return Color(red: 0.30, green: 0.48, blue: 0.95)
        case .listening:
            return Color(red: 0.14, green: 0.62, blue: 0.96)
        case .thinking:
            return Color(red: 0.42, green: 0.34, blue: 0.92)
        case .speaking:
            return Color(red: 0.96, green: 0.34, blue: 0.56)
        case .happy:
            return Color(red: 1.00, green: 0.76, blue: 0.42)
        case .sleepy:
            return Color(red: 0.28, green: 0.30, blue: 0.58)
        }
    }

    var symbolName: String {
        switch self {
        case .idle:
            return "sparkles"
        case .listening:
            return "waveform"
        case .thinking:
            return "ellipsis"
        case .speaking:
            return "bubble.left.fill"
        case .happy:
            return "heart.fill"
        case .sleepy:
            return "moon.zzz.fill"
        }
    }
}
