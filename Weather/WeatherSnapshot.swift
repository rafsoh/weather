// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

struct WeatherLocation: Equatable, Sendable {
    var name: String
    var latitude: Double
    var longitude: Double

    static let sanFrancisco = WeatherLocation(
        name: "San Francisco",
        latitude: 37.7749,
        longitude: -122.4194
    )
}

struct HourlyReading: Equatable, Sendable {
    var time: Date
    var temperatureCelsius: Double
    var condition: WeatherCondition
}

struct WeatherSnapshot: Equatable, Sendable {
    var locationName: String
    var temperatureCelsius: Double
    var condition: WeatherCondition
    var observedAt: Date
    var timeZone: TimeZone
    /// Hourly readings around `observedAt`. The view model keeps a short upcoming row.
    var hourly: [HourlyReading]
    /// True when the values are built-in sample data rather than a live forecast.
    var isSample: Bool
}
