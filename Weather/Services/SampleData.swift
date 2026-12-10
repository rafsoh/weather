// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Believable offline weather for ten cities, for previews, design review and CI screenshots.
enum SampleData {
    enum Scenario {
        case clearMild, windyCold, rainyNight, crispClear, hotSunny, snowy, thunderstorm, foggy, breezyClouds, downpour
    }

    struct Entry {
        var city: City
        var scenario: Scenario
    }

    static let all: [Entry] = [
        Entry(city: City(name: "San Francisco", region: "California, United States", latitude: 37.7749, longitude: -122.4194, timeZoneID: "America/Los_Angeles"), scenario: .clearMild),
        Entry(city: City(name: "London", region: "England, United Kingdom", latitude: 51.5074, longitude: -0.1278, timeZoneID: "Europe/London"), scenario: .rainyNight),
        Entry(city: City(name: "Tokyo", region: "Japan", latitude: 35.6762, longitude: 139.6503, timeZoneID: "Asia/Tokyo"), scenario: .crispClear),
        Entry(city: City(name: "New York", region: "New York, United States", latitude: 40.7128, longitude: -74.0060, timeZoneID: "America/New_York"), scenario: .windyCold),
        Entry(city: City(name: "Sydney", region: "New South Wales, Australia", latitude: -33.8688, longitude: 151.2093, timeZoneID: "Australia/Sydney"), scenario: .hotSunny),
        Entry(city: City(name: "Reykjavík", region: "Iceland", latitude: 64.1466, longitude: -21.9426, timeZoneID: "Atlantic/Reykjavik"), scenario: .snowy),
        Entry(city: City(name: "Mumbai", region: "Maharashtra, India", latitude: 19.0760, longitude: 72.8777, timeZoneID: "Asia/Kolkata"), scenario: .thunderstorm),
        Entry(city: City(name: "Lisbon", region: "Portugal", latitude: 38.7223, longitude: -9.1393, timeZoneID: "Europe/Lisbon"), scenario: .foggy),
        Entry(city: City(name: "Cape Town", region: "Western Cape, South Africa", latitude: -33.9249, longitude: 18.4241, timeZoneID: "Africa/Johannesburg"), scenario: .breezyClouds),
        Entry(city: City(name: "São Paulo", region: "São Paulo, Brazil", latitude: -23.5505, longitude: -46.6333, timeZoneID: "America/Sao_Paulo"), scenario: .downpour),
    ]

    static func cities(count: Int) -> [Entry] {
        Array(all.prefix(max(1, min(count, all.count))))
    }

    static func forecast(for city: City, scenario: Scenario, now: Date) -> Forecast {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = city.timeZone
        let startHour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let first = startHour.addingTimeInterval(-24 * 3600)
        var generator = SeededGenerator(seed: UInt64(abs(city.latitude * 1000 + city.longitude * 10)))

        var hours: [HourPoint] = []
        for index in 0 ..< (24 * 10) {
            let time = first.addingTimeInterval(Double(index) * 3600)
            let hoursFromNow = time.timeIntervalSince(startHour) / 3600
            let localHour = Double(calendar.component(.hour, from: time))
            hours.append(point(scenario: scenario, time: time, localHour: localHour, hoursFromNow: hoursFromNow, city: city, random: &generator))
        }

        var days: [DayPoint] = []
        let todayStart = calendar.startOfDay(for: now)
        for offset in -1 ..< 9 {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: todayStart) else { continue }
            let dayEnd = dayStart.addingTimeInterval(86400)
            let inDay = hours.filter { $0.time >= dayStart && $0.time < dayEnd }
            guard !inDay.isEmpty else { continue }
            let sun = Astronomy.sunTimes(dayStart: dayStart, latitude: city.latitude, longitude: city.longitude)
            let wettest = inDay.max { $0.precipitation < $1.precipitation }
            let midday = inDay.min { abs(calendar.component(.hour, from: $0.time) - 13) < abs(calendar.component(.hour, from: $1.time) - 13) }
            let representative = (wettest?.precipitation ?? 0) > 0.3 ? wettest : midday
            days.append(DayPoint(
                date: dayStart,
                weatherCode: representative?.weatherCode ?? 2,
                high: inDay.map(\.temperature).max() ?? 0,
                low: inDay.map(\.temperature).min() ?? 0,
                precipitationSum: inDay.map(\.precipitation).reduce(0, +),
                precipitationProbability: inDay.map(\.precipitationProbability).max() ?? 0,
                sunrise: sun.rise,
                sunset: sun.set,
                uvIndexMax: inDay.map(\.uvIndex).max() ?? 0,
                windMax: inDay.map(\.windSpeed).max() ?? 0
            ))
        }

        var current = hours.first { $0.time >= startHour } ?? hours[0]
        current.time = now
        return Forecast(fetchedAt: now, timeZoneID: city.timeZoneID, current: current, hourly: hours, daily: days)
    }

    private static func point(scenario: Scenario, time: Date, localHour: Double, hoursFromNow: Double, city: City, random: inout SeededGenerator) -> HourPoint {
        let diurnal = sin((localHour - 9) / 24 * 2 * .pi)
        let sun = Astronomy.sun(at: time, latitude: city.latitude, longitude: city.longitude)
        let isDay = sun.altitude > -0.833
        let jitter = Double.random(in: -0.6 ... 0.6, using: &random)
        let dayIndex = Int((hoursFromNow + 24) / 24)
        let dailyDrift = sin(Double(dayIndex) * 1.3) * 2

        var mean = 15.0, swing = 4.0, cloud = 20.0, code = 1, precip = 0.0, snow = 0.0, wind = 10.0, visibility = 24000.0, humidity = 60.0

        switch scenario {
        case .clearMild:
            mean = 13.5
            swing = 4.5
            cloud = 8
            code = 0
            wind = 9
            if hoursFromNow > 5, hoursFromNow < 16 {
                code = 45
                cloud = 70
                visibility = 1600
                humidity = 92
            }
            if dayIndex == 4 {
                code = 63
                cloud = 95
                precip = 3.2
            }
        case .windyCold:
            mean = 1.5
            swing = 3
            cloud = 45
            code = 2
            wind = 34
            humidity = 48
            if dayIndex == 2 {
                code = 73
                cloud = 95
                precip = 1.2
                snow = 1.4
            }
        case .rainyNight:
            mean = 7
            swing = 2.5
            cloud = 96
            code = 63
            precip = 2.6
            wind = 18
            humidity = 90
            visibility = 7000
            if hoursFromNow > 5 {
                code = 3
                precip = 0
                visibility = 18000
            }
            if hoursFromNow > 30 {
                code = 2
                cloud = 55
            }
            if dayIndex == 5 {
                code = 61
                cloud = 92
                precip = 1.1
            }
        case .crispClear:
            mean = 8
            swing = 5
            cloud = 5
            code = 0
            wind = 7
            humidity = 40
            if dayIndex == 3 {
                code = 3
                cloud = 90
            }
        case .hotSunny:
            mean = 25
            swing = 5.5
            cloud = 12
            code = 1
            wind = 16
            humidity = 55
            if dayIndex == 2 {
                code = 95
                cloud = 90
                precip = 6
            }
        case .snowy:
            mean = -3
            swing = 1.5
            cloud = 98
            code = 73
            precip = 1.4
            snow = 1.8
            wind = 22
            visibility = 3000
            humidity = 88
            if hoursFromNow > 10 {
                code = 75
                precip = 2.4
                snow = 3.2
                visibility = 900
            }
            if hoursFromNow > 30 {
                code = 3
                precip = 0
                snow = 0
                visibility = 20000
            }
        case .thunderstorm:
            mean = 28
            swing = 3
            cloud = 97
            code = 95
            precip = 9
            wind = 28
            humidity = 86
            visibility = 5000
            if hoursFromNow > 4 {
                code = 80
                precip = 2.5
            }
            if hoursFromNow > 12 {
                code = 2
                cloud = 55
                precip = 0
            }
        case .foggy:
            mean = 12
            swing = 3.5
            cloud = 75
            code = 45
            wind = 4
            visibility = 400
            humidity = 97
            if hoursFromNow > 4 {
                code = 2
                cloud = 45
                visibility = 15000
                humidity = 75
            }
        case .breezyClouds:
            mean = 21
            swing = 4
            cloud = 55
            code = 2
            wind = 30
            humidity = 62
        case .downpour:
            mean = 22
            swing = 2.5
            cloud = 100
            code = 82
            precip = 14
            wind = 20
            humidity = 95
            visibility = 2500
            if hoursFromNow > 3 {
                code = 61
                precip = 1.5
                visibility = 9000
            }
            if hoursFromNow > 14 {
                code = 3
                precip = 0
            }
        }

        let temperature = mean + dailyDrift + swing * diurnal + jitter
        let precipitation = precip > 0 ? precip * Double.random(in: 0.7 ... 1.3, using: &random) : 0
        let probability = precip > 0 ? Double.random(in: 70 ... 95, using: &random) : min(30, cloud / 4)
        let uv = isDay ? max(0, sin(max(0, sun.altitude) * .pi / 180) * 10 * (1 - cloud / 140)) : 0
        let feels = temperature - (wind > 15 ? (wind - 15) * 0.18 : 0) + (humidity > 80 && temperature > 24 ? 3 : 0)

        return HourPoint(
            time: time,
            temperature: temperature,
            apparentTemperature: feels,
            humidity: humidity,
            dewPoint: temperature - (100 - humidity) / 5,
            precipitationProbability: probability,
            precipitation: precipitation,
            snowfall: snow,
            weatherCode: code,
            cloudCover: cloud,
            visibility: visibility,
            windSpeed: wind * Double.random(in: 0.85 ... 1.15, using: &random),
            windDirection: 250 + Double.random(in: -25 ... 25, using: &random),
            windGusts: wind * 1.6,
            pressure: 1014 - precip * 1.5 + Double.random(in: -2 ... 2, using: &random),
            uvIndex: uv,
            isDay: isDay
        )
    }
}

/// A small deterministic random generator, so sample forecasts look the same on every run.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
