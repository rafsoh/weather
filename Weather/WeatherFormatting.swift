// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

struct HourlyForecastItem: Identifiable, Equatable, Sendable {
    var id: Date
    var timeText: String
    var temperatureText: String
    var symbolName: String
}

enum WeatherFormatting {
    /// How many upcoming hours the placeholder screen shows.
    static let hourlyLimit = 6

    static func temperature(_ celsius: Double) -> String {
        "\(Int(celsius.rounded()))°"
    }

    static func temperatureAccessibilityLabel(_ celsius: Double) -> String {
        "\(Int(celsius.rounded())) degrees Celsius"
    }

    /// Hour label for the placeholder row. The pattern is fixed so tests do not depend on the region.
    static func hour(_ date: Date, timeZone: TimeZone, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h a"
        return formatter.string(from: date)
    }

    static func hourlyItems(
        from snapshot: WeatherSnapshot,
        locale: Locale,
        limit: Int = hourlyLimit
    ) -> [HourlyForecastItem] {
        snapshot.hourly
            .sorted { $0.time < $1.time }
            .filter { $0.time >= snapshot.observedAt }
            .prefix(limit)
            .map { reading in
                HourlyForecastItem(
                    id: reading.time,
                    timeText: hour(reading.time, timeZone: snapshot.timeZone, locale: locale),
                    temperatureText: temperature(reading.temperatureCelsius),
                    symbolName: reading.condition.symbolName
                )
            }
    }
}
