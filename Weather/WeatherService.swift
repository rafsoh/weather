// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

protocol WeatherService: Sendable {
    /// Returns the current conditions and hourly readings for `location`.
    func currentWeather(for location: WeatherLocation) async throws -> WeatherSnapshot
}

enum WeatherServiceError: Error, Equatable, Sendable {
    /// The live provider is intentionally not connected yet.
    case notImplemented
    case invalidLocation
    case malformedForecast
}
