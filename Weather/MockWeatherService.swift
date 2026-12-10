// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Returns a fixed forecast and always marks it as sample data.
struct MockWeatherService: WeatherService {
    private let snapshot: WeatherSnapshot

    init(snapshot: WeatherSnapshot = .sample) {
        var snapshot = snapshot
        snapshot.isSample = true
        self.snapshot = snapshot
    }

    func currentWeather(for location: WeatherLocation) async throws -> WeatherSnapshot {
        var snapshot = snapshot
        snapshot.locationName = location.name
        snapshot.isSample = true
        return snapshot
    }
}

extension WeatherSnapshot {
    /// Illustrative San Francisco afternoon. Not a live observation.
    static let sample: WeatherSnapshot = {
        guard let timeZone = TimeZone(identifier: "America/Los_Angeles") else {
            preconditionFailure("America/Los_Angeles is missing from the time zone database")
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        func hour(_ value: Int) -> Date {
            guard let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: value)) else {
                preconditionFailure("Could not build the sample forecast date")
            }
            return date
        }

        return WeatherSnapshot(
            locationName: "San Francisco",
            temperatureCelsius: 16.2,
            condition: .partlyCloudy,
            observedAt: hour(13),
            timeZone: timeZone,
            hourly: [
                HourlyReading(time: hour(13), temperatureCelsius: 16.2, condition: .partlyCloudy),
                HourlyReading(time: hour(14), temperatureCelsius: 16.8, condition: .partlyCloudy),
                HourlyReading(time: hour(15), temperatureCelsius: 16.4, condition: .cloudy),
                HourlyReading(time: hour(16), temperatureCelsius: 15.7, condition: .cloudy),
                HourlyReading(time: hour(17), temperatureCelsius: 14.9, condition: .fog),
                HourlyReading(time: hour(18), temperatureCelsius: 14.1, condition: .fog),
            ],
            isSample: true
        )
    }()
}
