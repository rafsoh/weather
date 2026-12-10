// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Decodable subset of an Open-Meteo `/v1/forecast` payload.
/// Extra fields such as `current_units` are ignored.
struct OpenMeteoForecast: Decodable, Equatable, Sendable {
    var latitude: Double
    var longitude: Double
    var timezone: String
    var utcOffsetSeconds: Int
    var current: Current
    var hourly: Hourly

    struct Current: Decodable, Equatable, Sendable {
        var time: String
        var temperature2m: Double
        var weatherCode: Int

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case weatherCode = "weather_code"
        }
    }

    struct Hourly: Decodable, Equatable, Sendable {
        var time: [String]
        var temperature2m: [Double]
        var weatherCode: [Int]

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case weatherCode = "weather_code"
        }

        func readings(utcOffsetSeconds: Int) throws -> [HourlyReading] {
            guard time.count == temperature2m.count, time.count == weatherCode.count else {
                throw WeatherServiceError.malformedForecast
            }
            var readings: [HourlyReading] = []
            readings.reserveCapacity(time.count)
            for (offset, timeString) in time.enumerated() {
                let date = try OpenMeteoForecast.parse(time: timeString, utcOffsetSeconds: utcOffsetSeconds)
                readings.append(
                    HourlyReading(
                        time: date,
                        temperatureCelsius: temperature2m[offset],
                        condition: WeatherCondition(wmoCode: weatherCode[offset])
                    )
                )
            }
            return readings
        }
    }

    enum CodingKeys: String, CodingKey {
        case latitude
        case longitude
        case timezone
        case utcOffsetSeconds = "utc_offset_seconds"
        case current
        case hourly
    }

    static func decode(from data: Data) throws -> OpenMeteoForecast {
        try JSONDecoder().decode(OpenMeteoForecast.self, from: data)
    }

    func makeSnapshot(locationName: String) throws -> WeatherSnapshot {
        let observedAt = try Self.parse(time: current.time, utcOffsetSeconds: utcOffsetSeconds)
        return try WeatherSnapshot(
            locationName: locationName,
            temperatureCelsius: current.temperature2m,
            condition: WeatherCondition(wmoCode: current.weatherCode),
            observedAt: observedAt,
            timeZone: TimeZone(identifier: timezone) ?? .gmt,
            hourly: hourly.readings(utcOffsetSeconds: utcOffsetSeconds),
            isSample: false
        )
    }

    /// Open-Meteo sends clock times in the location's zone, without a `Z` suffix.
    /// Interpreting the clock as GMT and subtracting `utcOffsetSeconds` yields the UTC instant.
    static func parse(time: String, utcOffsetSeconds: Int) throws -> Date {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .gmt
        for format in ["yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: time) {
                return date.addingTimeInterval(TimeInterval(-utcOffsetSeconds))
            }
        }
        throw WeatherServiceError.malformedForecast
    }
}
