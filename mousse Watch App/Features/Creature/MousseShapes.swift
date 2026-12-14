//
//  MousseShapes.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import SwiftUI

// MARK: - Glass Coupe Shapes (Taça)

struct GlassBowlShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        // Slightly dipped front rim transitioning into a wide rounded dessert bowl
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(
            to: CGPoint(x: w, y: 0),
            control: CGPoint(x: w * 0.5, y: h * 0.24)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.5, y: h),
            control1: CGPoint(x: w * 0.98, y: h * 0.68),
            control2: CGPoint(x: w * 0.76, y: h)
        )
        path.addCurve(
            to: CGPoint(x: 0, y: 0),
            control1: CGPoint(x: w * 0.24, y: h),
            control2: CGPoint(x: w * 0.02, y: h * 0.68)
        )
        path.closeSubpath()
        return path
    }
}

struct GlassBackRimArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * 0.65))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: rect.height * 0.65),
            control: CGPoint(x: rect.width * 0.5, y: -rect.height * 0.45)
        )
        return path
    }
}

struct GlassFrontRimArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: 0),
            control: CGPoint(x: rect.width * 0.5, y: rect.height * 1.15)
        )
        return path
    }
}

struct GlassHighlightStreak: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width * 0.12, y: 0))
        path.addQuadCurve(
            to: CGPoint(x: rect.width * 0.85, y: rect.height),
            control: CGPoint(x: rect.width * 0.16, y: rect.height * 0.65)
        )
        return path
    }
}

struct GlassStemShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: CGPoint(x: w * 0.22, y: 0))
        path.addLine(to: CGPoint(x: w * 0.78, y: 0))
        path.addCurve(
            to: CGPoint(x: w * 0.88, y: h),
            control1: CGPoint(x: w * 0.62, y: h * 0.45),
            control2: CGPoint(x: w * 0.68, y: h * 0.78)
        )
        path.addLine(to: CGPoint(x: w * 0.12, y: h))
        path.addCurve(
            to: CGPoint(x: w * 0.22, y: 0),
            control1: CGPoint(x: w * 0.32, y: h * 0.78),
            control2: CGPoint(x: w * 0.38, y: h * 0.45)
        )
        path.closeSubpath()
        return path
    }
}

struct GlassFootShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: CGPoint(x: w * 0.36, y: 0))
        path.addLine(to: CGPoint(x: w * 0.64, y: 0))
        path.addCurve(
            to: CGPoint(x: w, y: h * 0.68),
            control1: CGPoint(x: w * 0.88, y: h * 0.15),
            control2: CGPoint(x: w, y: h * 0.45)
        )
        path.addQuadCurve(
            to: CGPoint(x: 0, y: h * 0.68),
            control: CGPoint(x: w * 0.5, y: h * 1.15)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.36, y: 0),
            control1: CGPoint(x: 0, y: h * 0.45),
            control2: CGPoint(x: w * 0.12, y: h * 0.15)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Mousse Creature Shapes

/// Fluffy dome at the top tapering neatly to nestle inside the glass coupe.
struct MousseCupBlobShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: CGPoint(x: w * 0.5, y: 0))
        path.addCurve(
            to: CGPoint(x: w, y: h * 0.48),
            control1: CGPoint(x: w * 0.85, y: 0),
            control2: CGPoint(x: w, y: h * 0.20)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.5, y: h),
            control1: CGPoint(x: w * 0.98, y: h * 0.85),
            control2: CGPoint(x: w * 0.76, y: h)
        )
        path.addCurve(
            to: CGPoint(x: 0, y: h * 0.48),
            control1: CGPoint(x: w * 0.24, y: h),
            control2: CGPoint(x: w * 0.02, y: h * 0.85)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.5, y: 0),
            control1: CGPoint(x: 0, y: h * 0.20),
            control2: CGPoint(x: w * 0.15, y: 0)
        )
        path.closeSubpath()
        return path
    }
}

struct MousseGlazeShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: .zero)
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: h * 0.56))
        path.addCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.72),
            control1: CGPoint(x: w * 0.92, y: h * 0.72),
            control2: CGPoint(x: w * 0.84, y: h * 0.92)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.54, y: h * 0.64),
            control1: CGPoint(x: w * 0.70, y: h * 0.45),
            control2: CGPoint(x: w * 0.62, y: h * 0.78)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.28, y: h * 0.76),
            control1: CGPoint(x: w * 0.44, y: h * 0.46),
            control2: CGPoint(x: w * 0.36, y: h * 0.96)
        )
        path.addCurve(
            to: CGPoint(x: 0, y: h * 0.58),
            control1: CGPoint(x: w * 0.18, y: h * 0.50),
            control2: CGPoint(x: w * 0.08, y: h * 0.72)
        )
        path.closeSubpath()
        return path
    }
}

struct MousseSwirlShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: CGPoint(x: w * 0.14, y: h))
        path.addCurve(
            to: CGPoint(x: w * 0.52, y: 0),
            control1: CGPoint(x: w * 0.06, y: h * 0.42),
            control2: CGPoint(x: w * 0.38, y: h * 0.16)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.88, y: h),
            control1: CGPoint(x: w * 0.74, y: h * 0.22),
            control2: CGPoint(x: w * 0.96, y: h * 0.58)
        )
        path.closeSubpath()
        return path
    }
}

struct LimeSliceShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.maxY),
            radius: rect.width * 0.5,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

struct StrawberryCapShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: CGPoint(x: w * 0.5, y: h))
        path.addCurve(
            to: CGPoint(x: 0, y: h * 0.28),
            control1: CGPoint(x: w * 0.14, y: h * 0.80),
            control2: CGPoint(x: 0, y: h * 0.52)
        )
        path.addQuadCurve(
            to: CGPoint(x: w, y: h * 0.28),
            control: CGPoint(x: w * 0.5, y: -h * 0.10)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.5, y: h),
            control1: CGPoint(x: w, y: h * 0.52),
            control2: CGPoint(x: w * 0.86, y: h * 0.80)
        )
        path.closeSubpath()
        return path
    }
}

struct HappyEyeArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: rect.height),
            control: CGPoint(x: rect.width * 0.5, y: -rect.height * 0.35)
        )
        return path
    }
}

struct SleepyEyeArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * 0.2))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: rect.height * 0.2),
            control: CGPoint(x: rect.width * 0.5, y: rect.height * 1.15)
        )
        return path
    }
}

struct SmileMouthShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: 0),
            control: CGPoint(x: rect.width * 0.5, y: rect.height * 1.6)
        )
        return path
    }
}

struct HappyOpenMouthShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * 0.15))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: rect.height * 0.15),
            control: CGPoint(x: rect.width * 0.5, y: -rect.height * 0.1)
        )
        path.addQuadCurve(
            to: CGPoint(x: 0, y: rect.height * 0.15),
            control: CGPoint(x: rect.width * 0.5, y: rect.height * 1.55)
        )
        path.closeSubpath()
        return path
    }
}
