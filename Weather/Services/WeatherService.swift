// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Forecasts and place search from Open-Meteo (open-meteo.com). Free, no API key.
/// Data is CC BY 4.0, and the app credits Open-Meteo on the city screen.
enum WeatherService {
    enum ServiceError: LocalizedError {
        case badResponse(Int)

        var errorDescription: String? {
            switch self {
            case .badResponse(let code): "The weather service answered with status \(code)."
            }
        }
    }

    private static let hourlyFields = [
        "temperature_2m", "apparent_temperature", "relative_humidity_2m", "dew_point_2m",
        "precipitation_probability", "precipitation", "snowfall", "weather_code", "cloud_cover",
        "visibility", "wind_speed_10m", "wind_direction_10m", "wind_gusts_10m", "pressure_msl",
        "uv_index", "is_day",
    ].joined(separator: ",")

    /// The variables Open-Meteo documents for current conditions. The rest are taken from the hourly forecast.
    private static let currentFields = [
        "temperature_2m", "apparent_temperature", "relative_humidity_2m", "precipitation", "snowfall",
        "weather_code", "cloud_cover", "wind_speed_10m", "wind_direction_10m", "wind_gusts_10m",
        "pressure_msl", "is_day",
    ].joined(separator: ",")

    private static let dailyFields = [
        "weather_code", "temperature_2m_max", "temperature_2m_min", "precipitation_sum",
        "precipitation_probability_max", "sunrise", "sunset", "uv_index_max", "wind_speed_10m_max",
    ].joined(separator: ",")

    static func forecast(latitude: Double, longitude: Double) async throws -> Forecast {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: currentFields),
            URLQueryItem(name: "hourly", value: hourlyFields),
            URLQueryItem(name: "daily", value: dailyFields),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "past_days", value: "1"),
            URLQueryItem(name: "forecast_days", value: "10"),
            URLQueryItem(name: "wind_speed_unit", value: "kmh"),
        ]
        let data = try await fetch(components.url!)
        return try decodeForecast(data)
    }

    /// Reads an Open-Meteo forecast response requested with `timeformat=unixtime`.
    static func decodeForecast(_ data: Data) throws -> Forecast {
        try JSONDecoder().decode(OMForecast.self, from: data).forecast()
    }

    static func search(_ query: String) async throws -> [City] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: trimmed),
            URLQueryItem(name: "count", value: "12"),
            URLQueryItem(name: "language", value: Locale.current.language.languageCode?.identifier ?? "en"),
            URLQueryItem(name: "format", value: "json"),
        ]
        let data = try await fetch(components.url!)
        let response = try JSONDecoder().decode(OMSearch.self, from: data)
        return (response.results ?? []).map { place in
            let region = [place.admin1, place.country].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: ", ")
            return City(
                name: place.name,
                region: region,
                latitude: place.latitude,
                longitude: place.longitude,
                timeZoneID: place.timezone ?? TimeZone.current.identifier
            )
        }
    }

    private static func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
            throw ServiceError.badResponse(http.statusCode)
        }
        return data
    }
}

// MARK: - Open-Meteo responses

private struct OMSearch: Decodable {
    struct Place: Decodable {
        var name: String
        var latitude: Double
        var longitude: Double
        var country: String?
        var admin1: String?
        var timezone: String?
    }

    var results: [Place]?
}

private struct OMValues: Decodable {
    var time: [Double]
    var temperature: [Double?]
    var apparentTemperature: [Double?]
    var humidity: [Double?]
    var dewPoint: [Double?]
    var precipitationProbability: [Double?]
    var precipitation: [Double?]
    var snowfall: [Double?]
    var weatherCode: [Double?]
    var cloudCover: [Double?]
    var visibility: [Double?]
    var windSpeed: [Double?]
    var windDirection: [Double?]
    var windGusts: [Double?]
    var pressure: [Double?]
    var uvIndex: [Double?]
    var isDay: [Double?]

    enum CodingKeys: String, CodingKey {
        case time
        case temperature = "temperature_2m"
        case apparentTemperature = "apparent_temperature"
        case humidity = "relative_humidity_2m"
        case dewPoint = "dew_point_2m"
        case precipitationProbability = "precipitation_probability"
        case precipitation
        case snowfall
        case weatherCode = "weather_code"
        case cloudCover = "cloud_cover"
        case visibility
        case windSpeed = "wind_speed_10m"
        case windDirection = "wind_direction_10m"
        case windGusts = "wind_gusts_10m"
        case pressure = "pressure_msl"
        case uvIndex = "uv_index"
        case isDay = "is_day"
    }

    /// Decodes either the hourly arrays or the single `current` object, which has the same keys with scalar values.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func list(_ key: CodingKeys) -> [Double?] {
            if let values = try? container.decode([Double?].self, forKey: key) {
                return values
            }
            if let value = try? container.decode(Double.self, forKey: key) {
                return [value]
            }
            return []
        }
        time = list(.time).compactMap(\.self)
        temperature = list(.temperature)
        apparentTemperature = list(.apparentTemperature)
        humidity = list(.humidity)
        dewPoint = list(.dewPoint)
        precipitationProbability = list(.precipitationProbability)
        precipitation = list(.precipitation)
        snowfall = list(.snowfall)
        weatherCode = list(.weatherCode)
        cloudCover = list(.cloudCover)
        visibility = list(.visibility)
        windSpeed = list(.windSpeed)
        windDirection = list(.windDirection)
        windGusts = list(.windGusts)
        pressure = list(.pressure)
        uvIndex = list(.uvIndex)
        isDay = list(.isDay)
    }

    var points: [HourPoint] {
        time.indices.map { index in
            func value(_ values: [Double?], _ fallback: Double = 0) -> Double {
                index < values.count ? (values[index] ?? fallback) : fallback
            }
            return HourPoint(
                time: Date(timeIntervalSince1970: time[index]),
                temperature: value(temperature),
                apparentTemperature: value(apparentTemperature, value(temperature)),
                humidity: value(humidity),
                dewPoint: value(dewPoint),
                precipitationProbability: value(precipitationProbability),
                precipitation: value(precipitation),
                snowfall: value(snowfall),
                weatherCode: Int(value(weatherCode)),
                cloudCover: value(cloudCover),
                visibility: value(visibility, 20000),
                windSpeed: value(windSpeed),
                windDirection: value(windDirection),
                windGusts: value(windGusts),
                pressure: value(pressure, 1013),
                uvIndex: value(uvIndex),
                isDay: value(isDay, 1) > 0.5
            )
        }
    }
}

private struct OMDaily: Decodable {
    var time: [Double]
    var weatherCode: [Double?]
    var high: [Double?]
    var low: [Double?]
    var precipitationSum: [Double?]
    var precipitationProbability: [Double?]
    var sunrise: [Double?]
    var sunset: [Double?]
    var uvIndexMax: [Double?]
    var windMax: [Double?]

    enum CodingKeys: String, CodingKey {
        case time
        case weatherCode = "weather_code"
        case high = "temperature_2m_max"
        case low = "temperature_2m_min"
        case precipitationSum = "precipitation_sum"
        case precipitationProbability = "precipitation_probability_max"
        case sunrise
        case sunset
        case uvIndexMax = "uv_index_max"
        case windMax = "wind_speed_10m_max"
    }

    var points: [DayPoint] {
        time.indices.map { index in
            func value(_ values: [Double?]) -> Double? {
                index < values.count ? values[index] : nil
            }
            return DayPoint(
                date: Date(timeIntervalSince1970: time[index]),
                weatherCode: Int(value(weatherCode) ?? 2),
                high: value(high) ?? 0,
                low: value(low) ?? 0,
                precipitationSum: value(precipitationSum) ?? 0,
                precipitationProbability: value(precipitationProbability) ?? 0,
                sunrise: value(sunrise).map { Date(timeIntervalSince1970: $0) },
                sunset: value(sunset).map { Date(timeIntervalSince1970: $0) },
                uvIndexMax: value(uvIndexMax) ?? 0,
                windMax: value(windMax) ?? 0
            )
        }
    }
}

private struct OMForecast: Decodable {
    var timezone: String
    var current: OMValues
    var hourly: OMValues
    var daily: OMDaily

    func forecast() -> Forecast {
        let hours = hourly.points
        let observedAt = current.time.first.map { Date(timeIntervalSince1970: $0) } ?? Date()
        var base = Forecast(fetchedAt: Date(), timeZoneID: timezone, current: hours.first ?? .blank, hourly: hours, daily: daily.points)
        // Start from the hourly forecast at the observation time, then take every value the current block has.
        var now = hours.isEmpty ? HourPoint.blank : base.conditions(at: observedAt)
        now.time = observedAt
        func take(_ values: [Double?]) -> Double? {
            values.first ?? nil
        }
        if let v = take(current.temperature) {
            now.temperature = v
        }
        if let v = take(current.apparentTemperature) {
            now.apparentTemperature = v
        }
        if let v = take(current.humidity) {
            now.humidity = v
        }
        if let v = take(current.precipitation) {
            now.precipitation = v
        }
        if let v = take(current.snowfall) {
            now.snowfall = v
        }
        if let v = take(current.weatherCode) {
            now.weatherCode = Int(v)
        }
        if let v = take(current.cloudCover) {
            now.cloudCover = v
        }
        if let v = take(current.windSpeed) {
            now.windSpeed = v
        }
        if let v = take(current.windDirection) {
            now.windDirection = v
        }
        if let v = take(current.windGusts) {
            now.windGusts = v
        }
        if let v = take(current.pressure) {
            now.pressure = v
        }
        if let v = take(current.isDay) {
            now.isDay = v > 0.5
        }
        base.current = now
        return base
    }
}

extension HourPoint {
    static let blank = HourPoint(
        time: Date(), temperature: 0, apparentTemperature: 0, humidity: 0, dewPoint: 0,
        precipitationProbability: 0, precipitation: 0, snowfall: 0, weatherCode: 0, cloudCover: 0,
        visibility: 20000, windSpeed: 0, windDirection: 0, windGusts: 0, pressure: 1013, uvIndex: 0, isDay: true
    )
}
