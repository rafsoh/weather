// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Writes the one-line forecast under each city, for example "Rain until 2 AM, then clearing."
@MainActor
enum Summary {
    static func line(for forecast: Forecast, at date: Date, unit: TemperatureUnit) -> String {
        let now = forecast.conditions(at: date)
        let ahead = forecast.hours(from: date, count: 12)
        let tz = forecast.timeZone

        func isWet(_ point: HourPoint) -> Bool {
            point.precipitation >= 0.1 || (point.condition.isPrecipitation && point.precipitationProbability >= 40)
        }
        func kind(_ point: HourPoint) -> String {
            if point.condition == .thunderstorm {
                return "Storms"
            }
            if point.condition.isSnow || point.snowfall > point.precipitation * 0.5 && point.snowfall > 0 {
                return "Snow"
            }
            if point.condition == .drizzle {
                return "Drizzle"
            }
            return "Rain"
        }

        if isWet(now) {
            if let dry = ahead.first(where: { !isWet($0) && $0.time > date }) {
                return "\(kind(now)) until \(LocalTime.hour(dry.time, in: tz)), then \(dry.cloudCover > 70 ? "staying grey" : "clearing")."
            }
            return "\(kind(now)) for the next 12 hours."
        }
        if let wet = ahead.first(where: { isWet($0) && $0.time > date }) {
            let chance = Int(wet.precipitationProbability.rounded())
            return "\(kind(wet)) from \(LocalTime.hour(wet.time, in: tz))\(chance >= 30 ? ", \(chance)% chance" : "")."
        }
        if now.condition == .fog || now.visibility < 1000 {
            if let clear = ahead.first(where: { $0.visibility > 3000 && $0.condition != .fog }) {
                return "Fog lifting around \(LocalTime.hour(clear.time, in: tz))."
            }
            return "Fog hanging around."
        }
        if let fog = ahead.first(where: { $0.condition == .fog || $0.visibility < 1000 }) {
            return "\(now.condition.label). Fog rolls in around \(LocalTime.hour(fog.time, in: tz))."
        }
        if now.windGusts > 55 {
            return "\(now.condition.label), gusts up to \(unit.formatWind(now.windGusts))."
        }
        if let peak = ahead.max(by: { $0.uvIndex < $1.uvIndex }), peak.uvIndex >= 8 {
            return "\(now.condition.label). UV \(Int(peak.uvIndex.rounded())) around \(LocalTime.hour(peak.time, in: tz))."
        }
        if let last = ahead.last {
            let change = last.temperature - now.temperature
            if change <= -5 {
                return "\(now.condition.label), cooling to \(unit.format(last.temperature)) by \(LocalTime.hour(last.time, in: tz))."
            }
            if change >= 5 {
                return "\(now.condition.label), warming to \(unit.format(last.temperature)) by \(LocalTime.hour(last.time, in: tz))."
            }
        }
        return "\(now.condition.label) and dry."
    }

    /// A word for the time of day in that city, shown when the bands are short.
    static func period(for date: Date, city: City) -> String {
        let altitude = Astronomy.sun(at: date, latitude: city.latitude, longitude: city.longitude).altitude
        let hour = LocalTime.hourOfDay(date, in: city.timeZone)
        switch altitude {
        case ..<(-12): return hour < 12 ? "Before dawn" : "Night"
        case ..<(-0.8): return hour < 12 ? "Dawn" : "Dusk"
        case ..<8: return hour < 12 ? "Sunrise" : "Golden hour"
        default: return hour < 12 ? "Morning" : (hour < 17 ? "Afternoon" : "Evening")
        }
    }
}

@MainActor
enum LocalTime {
    private static var cache: [String: DateFormatter] = [:]

    private static func formatter(_ template: String, _ tz: TimeZone) -> DateFormatter {
        let key = template + tz.identifier
        if let cached = cache[key] {
            return cached
        }
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.timeZone = tz
        formatter.setLocalizedDateFormatFromTemplate(template)
        cache[key] = formatter
        return formatter
    }

    /// "4 PM" or "16".
    static func hour(_ date: Date, in tz: TimeZone) -> String {
        formatter("j", tz).string(from: date)
    }

    /// "4:10 PM" or "16:10".
    static func time(_ date: Date, in tz: TimeZone) -> String {
        formatter("jmm", tz).string(from: date)
    }

    /// "Thu".
    static func weekday(_ date: Date, in tz: TimeZone) -> String {
        formatter("EEE", tz).string(from: date)
    }

    /// "Thursday, 10 December".
    static func day(_ date: Date, in tz: TimeZone) -> String {
        formatter("EEEEdMMMM", tz).string(from: date)
    }

    nonisolated static func hourOfDay(_ date: Date, in tz: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz
        return calendar.component(.hour, from: date)
    }

    nonisolated static func isSameDay(_ a: Date, _ b: Date, in tz: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz
        return calendar.isDate(a, inSameDayAs: b)
    }

    /// "+8h", "−3h" or "same time", relative to the device's own time zone.
    nonisolated static func offsetLabel(for tz: TimeZone, at date: Date) -> String {
        let difference = tz.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)
        if difference == 0 {
            return "Same time"
        }
        let hours = Double(difference) / 3600
        let text = hours == hours.rounded() ? "\(Int(abs(hours)))" : String(format: "%.1f", abs(hours))
        return hours > 0 ? "+\(text)h" : "−\(text)h"
    }
}
