// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// One hour of forecast. Temperatures are Celsius, wind km/h, precipitation mm, visibility metres.
struct HourPoint: Codable, Hashable {
    var time: Date
    var temperature: Double
    var apparentTemperature: Double
    var humidity: Double
    var dewPoint: Double
    var precipitationProbability: Double
    var precipitation: Double
    var snowfall: Double
    var weatherCode: Int
    var cloudCover: Double
    var visibility: Double
    var windSpeed: Double
    var windDirection: Double
    var windGusts: Double
    var pressure: Double
    var uvIndex: Double
    var isDay: Bool

    var condition: Condition {
        Condition(wmo: weatherCode)
    }
}

struct DayPoint: Codable, Hashable {
    /// Local midnight that starts the day.
    var date: Date
    var weatherCode: Int
    var high: Double
    var low: Double
    var precipitationSum: Double
    var precipitationProbability: Double
    var sunrise: Date?
    var sunset: Date?
    var uvIndexMax: Double
    var windMax: Double

    var condition: Condition {
        Condition(wmo: weatherCode)
    }
}

struct Forecast: Codable {
    var fetchedAt: Date
    var timeZoneID: String
    /// Current conditions, as one hour point at the moment it was observed.
    var current: HourPoint
    /// Hourly points from 24 hours ago to about 9 days ahead.
    var hourly: [HourPoint]
    var daily: [DayPoint]

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneID) ?? .current
    }

    /// Conditions at `date`, blended between the two nearest hours.
    /// Within the first hour after the forecast was fetched the observed current conditions are used.
    func conditions(at date: Date) -> HourPoint {
        if abs(date.timeIntervalSince(current.time)) < 20 * 60 || hourly.isEmpty {
            return current
        }
        guard let after = hourly.firstIndex(where: { $0.time >= date }) else { return hourly[hourly.count - 1] }
        if after == 0 {
            return hourly[0]
        }
        let a = hourly[after - 1]
        let b = hourly[after]
        let span = b.time.timeIntervalSince(a.time)
        let t = span > 0 ? date.timeIntervalSince(a.time) / span : 0
        return HourPoint.blend(a, b, t: t, time: date)
    }

    /// The hourly points from `start` for `count` hours.
    func hours(from start: Date, count: Int) -> [HourPoint] {
        let first = hourly.firstIndex(where: { $0.time > start.addingTimeInterval(-3600) }) ?? hourly.count
        return Array(hourly[first ..< min(hourly.count, first + count)])
    }

    func day(containing date: Date) -> DayPoint? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return daily.first { calendar.isDate($0.date, inSameDayAs: date) }
    }

    /// Temperature change from the same time yesterday, when the forecast includes yesterday.
    func changeSinceYesterday(at date: Date) -> Double? {
        let yesterday = date.addingTimeInterval(-86400)
        guard let first = hourly.first, first.time <= yesterday else { return nil }
        return conditions(at: date).temperature - conditions(at: yesterday).temperature
    }
}

extension HourPoint {
    static func blend(_ a: HourPoint, _ b: HourPoint, t: Double, time: Date) -> HourPoint {
        func mix(_ x: Double, _ y: Double) -> Double {
            x + (y - x) * t
        }
        func mixAngle(_ x: Double, _ y: Double) -> Double {
            var delta = (y - x).truncatingRemainder(dividingBy: 360)
            if delta > 180 {
                delta -= 360
            }
            if delta < -180 {
                delta += 360
            }
            return (x + delta * t + 360).truncatingRemainder(dividingBy: 360)
        }
        let nearest = t < 0.5 ? a : b
        return HourPoint(
            time: time,
            temperature: mix(a.temperature, b.temperature),
            apparentTemperature: mix(a.apparentTemperature, b.apparentTemperature),
            humidity: mix(a.humidity, b.humidity),
            dewPoint: mix(a.dewPoint, b.dewPoint),
            precipitationProbability: mix(a.precipitationProbability, b.precipitationProbability),
            precipitation: mix(a.precipitation, b.precipitation),
            snowfall: mix(a.snowfall, b.snowfall),
            weatherCode: nearest.weatherCode,
            cloudCover: mix(a.cloudCover, b.cloudCover),
            visibility: mix(a.visibility, b.visibility),
            windSpeed: mix(a.windSpeed, b.windSpeed),
            windDirection: mixAngle(a.windDirection, b.windDirection),
            windGusts: mix(a.windGusts, b.windGusts),
            pressure: mix(a.pressure, b.pressure),
            uvIndex: mix(a.uvIndex, b.uvIndex),
            isDay: nearest.isDay
        )
    }
}
