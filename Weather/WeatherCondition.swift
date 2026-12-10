// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

enum WeatherCondition: Equatable, Sendable {
    case clear
    case partlyCloudy
    case cloudy
    case fog
    case drizzle
    case rain
    case snow
    case thunderstorm
    case unknown

    init(wmoCode: Int) {
        switch wmoCode {
        case 0, 1:
            self = .clear
        case 2:
            self = .partlyCloudy
        case 3:
            self = .cloudy
        case 45, 48:
            self = .fog
        case 51, 53, 55, 56, 57:
            self = .drizzle
        case 61, 63, 65, 66, 67, 80, 81, 82:
            self = .rain
        case 71, 73, 75, 77, 85, 86:
            self = .snow
        case 95, 96, 99:
            self = .thunderstorm
        default:
            self = .unknown
        }
    }

    var symbolName: String {
        switch self {
        case .clear:
            "sun.max.fill"
        case .partlyCloudy:
            "cloud.sun.fill"
        case .cloudy:
            "cloud.fill"
        case .fog:
            "cloud.fog.fill"
        case .drizzle:
            "cloud.drizzle.fill"
        case .rain:
            "cloud.rain.fill"
        case .snow:
            "cloud.snow.fill"
        case .thunderstorm:
            "cloud.bolt.rain.fill"
        case .unknown:
            "questionmark.circle"
        }
    }

    var label: String {
        switch self {
        case .clear:
            "Clear"
        case .partlyCloudy:
            "Partly cloudy"
        case .cloudy:
            "Cloudy"
        case .fog:
            "Fog"
        case .drizzle:
            "Drizzle"
        case .rain:
            "Rain"
        case .snow:
            "Snow"
        case .thunderstorm:
            "Thunderstorm"
        case .unknown:
            "Unknown"
        }
    }
}
