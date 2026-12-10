// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Placeholder for the Open-Meteo forecast API.
///
/// Forecasts come from https://api.open-meteo.com/v1/forecast and do not require an API key.
/// `currentWeather(for:)` does not perform a network request.
struct OpenMeteoWeatherService: WeatherService {
    static let endpoint = URL(string: "https://api.open-meteo.com/v1/forecast")!

    /// Builds the forecast URL for `location`. This does not access the network.
    static func makeForecastURL(for location: WeatherLocation) -> URL? {
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.queryItems = [
            URLQueryItem(name: "latitude", value: coordinate(location.latitude)),
            URLQueryItem(name: "longitude", value: coordinate(location.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        return components.url
    }

    func currentWeather(for location: WeatherLocation) async throws -> WeatherSnapshot {
        // TODO: GET `Self.makeForecastURL(for: location)`, decode `OpenMeteoForecast`,
        // and return `makeSnapshot(locationName:)`. Open-Meteo does not require an API key.
        // This placeholder must not send a request.
        guard Self.isValid(location) else {
            throw WeatherServiceError.invalidLocation
        }
        throw WeatherServiceError.notImplemented
    }

    private static func isValid(_ location: WeatherLocation) -> Bool {
        (-90.0 ... 90.0).contains(location.latitude) && (-180.0 ... 180.0).contains(location.longitude)
    }

    private static func coordinate(_ value: Double) -> String {
        String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
