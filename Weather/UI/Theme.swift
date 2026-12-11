// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UIKit

enum Allo: String {
    case light = "Allo-Light"
    case regular = "Allo-Regular"
    case medium = "Allo-Medium"
    case semibold = "Allo-SemiBold"
}

extension Font {
    /// Allo at a fixed design size that still follows Dynamic Type through `style`.
    static func allo(_ size: CGFloat, _ weight: Allo = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.rawValue, size: size, relativeTo: style)
    }

    /// Allo for very large numerals that should not grow with Dynamic Type.
    static func alloDisplay(_ size: CGFloat, _ weight: Allo = .light) -> Font {
        .custom(weight.rawValue, fixedSize: size)
    }
}

extension UIFont {
    static func allo(_ size: CGFloat, _ weight: Allo = .regular) -> UIFont {
        UIFont(name: weight.rawValue, size: size) ?? .systemFont(ofSize: size)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    init(_ rgb: SIMD3<Float>, opacity: Double = 1) {
        self.init(.sRGB, red: Double(rgb.x), green: Double(rgb.y), blue: Double(rgb.z), opacity: opacity)
    }

    /// Text is always white. The skies are tuned so white always reads, helped by a soft shadow.
    static let ink = Color.white
}

/// Colors for temperatures, from deep cold to extreme heat. Used by range bars and charts.
enum TemperatureColor {
    private static let stops: [(celsius: Double, rgb: SIMD3<Float>)] = [
        (-25, SIMD3(0.55, 0.47, 0.98)),
        (-10, SIMD3(0.42, 0.62, 1.00)),
        (0, SIMD3(0.44, 0.80, 0.98)),
        (8, SIMD3(0.49, 0.86, 0.76)),
        (15, SIMD3(0.97, 0.85, 0.40)),
        (22, SIMD3(1.00, 0.68, 0.30)),
        (30, SIMD3(1.00, 0.45, 0.28)),
        (40, SIMD3(0.92, 0.22, 0.32)),
    ]

    static func rgb(celsius: Double) -> SIMD3<Float> {
        guard let first = stops.first, let last = stops.last else { return .zero }
        if celsius <= first.celsius {
            return first.rgb
        }
        if celsius >= last.celsius {
            return last.rgb
        }
        for index in 1 ..< stops.count where celsius <= stops[index].celsius {
            let a = stops[index - 1]
            let b = stops[index]
            let t = Float((celsius - a.celsius) / (b.celsius - a.celsius))
            return a.rgb + (b.rgb - a.rgb) * t
        }
        return last.rgb
    }

    static func color(celsius: Double) -> Color {
        Color(rgb(celsius: celsius))
    }

    static func gradient(from low: Double, to high: Double) -> LinearGradient {
        let steps = 6
        let colors = (0 ... steps).map { step in
            color(celsius: low + (high - low) * Double(step) / Double(steps))
        }
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }
}

extension View {
    /// White text with a soft, wide shadow that keeps it legible on the brightest skies.
    func skyInk() -> some View {
        foregroundStyle(Color.ink)
            .shadow(color: .black.opacity(0.18), radius: 12, y: 1)
            .shadow(color: .black.opacity(0.12), radius: 2, y: 0.5)
    }
}
