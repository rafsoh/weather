// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

enum TemperatureUnit: String, CaseIterable, Identifiable {
    case celsius
    case fahrenheit

    var id: String {
        rawValue
    }

    static var localeDefault: TemperatureUnit {
        Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
    }

    var title: String {
        self == .celsius ? "Celsius" : "Fahrenheit"
    }

    func value(_ celsius: Double) -> Double {
        self == .celsius ? celsius : celsius * 9 / 5 + 32
    }

    /// A rounded temperature with a degree sign, for example "17°".
    func format(_ celsius: Double) -> String {
        "\(Int(value(celsius).rounded()))°"
    }

    /// A signed difference, for example "+3°" or "−2°".
    func formatDelta(_ celsiusDelta: Double) -> String {
        let delta = self == .celsius ? celsiusDelta : celsiusDelta * 9 / 5
        let rounded = Int(delta.rounded())
        if rounded == 0 {
            return "±0°"
        }
        return rounded > 0 ? "+\(rounded)°" : "−\(abs(rounded))°"
    }

    func formatWind(_ kmh: Double) -> String {
        self == .celsius ? "\(Int(kmh.rounded())) km/h" : "\(Int((kmh / 1.609).rounded())) mph"
    }

    func formatDistance(_ metres: Double) -> String {
        if self == .celsius {
            return metres >= 10000 ? "\(Int((metres / 1000).rounded())) km" : String(format: "%.1f km", metres / 1000)
        }
        let miles = metres / 1609.34
        return miles >= 10 ? "\(Int(miles.rounded())) mi" : String(format: "%.1f mi", miles)
    }

    func formatPrecipitation(_ mm: Double) -> String {
        if self == .celsius {
            return mm < 10 ? String(format: "%.1f mm", mm) : "\(Int(mm.rounded())) mm"
        }
        return String(format: "%.2f in", mm / 25.4)
    }
}

enum Compass {
    static func point(_ degrees: Double) -> String {
        let names = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let index = Int(((degrees.truncatingRemainder(dividingBy: 360) + 360 + 22.5) / 45).rounded(.down)) % 8
        return names[index]
    }
}
