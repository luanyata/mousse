//
//  MousseFlavor.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import SwiftUI

/// Available dessert flavors for the Mousse mascot.
enum MousseFlavor: String, CaseIterable, Identifiable, Hashable {
    case lime
    case chocolate
    case strawberry
    case passionFruit

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lime:
            return "Limão"
        case .chocolate:
            return "Chocolate"
        case .strawberry:
            return "Morango"
        case .passionFruit:
            return "Maracujá"
        }
    }

    var tagline: String {
        switch self {
        case .lime:
            return "Cítrico e refrescante"
        case .chocolate:
            return "Cremoso e intenso"
        case .strawberry:
            return "Doce e suave"
        case .passionFruit:
            return "Calminho e tropical"
        }
    }

    /// Top highlight color of the mousse body.
    var bodyTopColor: Color {
        switch self {
        case .lime:
            return Color(red: 0.67, green: 0.93, blue: 0.50)
        case .chocolate:
            return Color(red: 0.62, green: 0.39, blue: 0.25)
        case .strawberry:
            return Color(red: 1.00, green: 0.63, blue: 0.74)
        case .passionFruit:
            return Color(red: 1.00, green: 0.84, blue: 0.32)
        }
    }

    /// Deeper base color of the mousse body.
    var bodyBottomColor: Color {
        switch self {
        case .lime:
            return Color(red: 0.38, green: 0.76, blue: 0.34)
        case .chocolate:
            return Color(red: 0.38, green: 0.21, blue: 0.13)
        case .strawberry:
            return Color(red: 0.91, green: 0.33, blue: 0.51)
        case .passionFruit:
            return Color(red: 0.95, green: 0.58, blue: 0.12)
        }
    }

    /// Glossy syrup/glaze color on top of the mousse.
    var glazeColor: Color {
        switch self {
        case .lime:
            return Color(red: 0.98, green: 0.99, blue: 0.94) // Chantilly cream
        case .chocolate:
            return Color(red: 0.24, green: 0.12, blue: 0.07) // Rich dark ganache
        case .strawberry:
            return Color(red: 0.85, green: 0.14, blue: 0.32) // Strawberry coulis
        case .passionFruit:
            return Color(red: 0.98, green: 0.66, blue: 0.08) // Passionfruit glaze
        }
    }

    /// Whipped cream / swirl color on the very top.
    var swirlColor: Color {
        switch self {
        case .lime:
            return Color(red: 0.99, green: 1.00, blue: 0.96)
        case .chocolate:
            return Color(red: 0.96, green: 0.89, blue: 0.82)
        case .strawberry:
            return Color(red: 1.00, green: 0.95, blue: 0.97)
        case .passionFruit:
            return Color(red: 1.00, green: 0.96, blue: 0.84)
        }
    }

    /// Accent color for UI badges and cheeks.
    var accentColor: Color {
        switch self {
        case .lime:
            return Color(red: 0.56, green: 0.90, blue: 0.42)
        case .chocolate:
            return Color(red: 0.84, green: 0.56, blue: 0.36)
        case .strawberry:
            return Color(red: 1.00, green: 0.46, blue: 0.64)
        case .passionFruit:
            return Color(red: 1.00, green: 0.76, blue: 0.20)
        }
    }

    /// Facial feature ink color tuned for contrast against each flavor.
    var faceInkColor: Color {
        switch self {
        case .chocolate:
            return Color(red: 0.12, green: 0.06, blue: 0.04)
        default:
            return Color(red: 0.11, green: 0.12, blue: 0.20)
        }
    }
}
