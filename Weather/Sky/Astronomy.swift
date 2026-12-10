// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Low-precision solar and lunar positions. Accurate to well under a degree for the sun,
/// which is far more than a painted sky needs.
enum Astronomy {
    struct Position {
        /// Degrees above the horizon. Negative below it.
        var altitude: Double
        /// Degrees clockwise from north.
        var azimuth: Double
        /// Local hour angle in degrees, -180...180. Zero at the meridian.
        var hourAngle: Double
    }

    private static let rad = Double.pi / 180

    static func julianDay(_ date: Date) -> Double {
        date.timeIntervalSince1970 / 86400 + 2_440_587.5
    }

    static func sun(at date: Date, latitude: Double, longitude: Double) -> Position {
        let n = julianDay(date) - 2_451_545.0
        let meanLongitude = normalize(280.460 + 0.985_647_4 * n)
        let meanAnomaly = normalize(357.528 + 0.985_600_3 * n) * rad
        let eclipticLongitude = (meanLongitude + 1.915 * sin(meanAnomaly) + 0.020 * sin(2 * meanAnomaly)) * rad
        let obliquity = (23.439 - 0.000_000_4 * n) * rad
        let rightAscension = atan2(cos(obliquity) * sin(eclipticLongitude), cos(eclipticLongitude))
        let declination = asin(sin(obliquity) * sin(eclipticLongitude))
        return position(rightAscension: rightAscension, declination: declination, n: n, latitude: latitude, longitude: longitude)
    }

    /// Moon phase from 0 (new) through 0.5 (full) back to 1.
    static func moonPhase(at date: Date) -> Double {
        let synodicMonth = 29.530_588_853
        let knownNewMoon = 2_451_550.26
        let phase = (julianDay(date) - knownNewMoon) / synodicMonth
        return phase - floor(phase)
    }

    /// The moon's position, simplified: it trails the sun by its phase and stays near the celestial equator.
    static func moon(at date: Date, latitude: Double, longitude: Double) -> Position {
        let n = julianDay(date) - 2_451_545.0
        let phase = moonPhase(at: date)
        let solar = sun(at: date, latitude: latitude, longitude: longitude)
        // The sun's right ascension, recovered from its hour angle, plus the phase angle.
        let siderealDegrees = normalize(280.460_618_37 + 360.985_647_366_29 * n + longitude)
        let sunRA = (siderealDegrees - solar.hourAngle) * rad
        let moonRA = sunRA + phase * 2 * .pi
        // Swing the declination with the phase so the moon does not sit on one line all month.
        let declination = 18.0 * sin(phase * 2 * .pi + 0.8) * rad
        return position(rightAscension: moonRA, declination: declination, n: n, latitude: latitude, longitude: longitude)
    }

    private static func position(rightAscension: Double, declination: Double, n: Double, latitude: Double, longitude: Double) -> Position {
        let sidereal = normalize(280.460_618_37 + 360.985_647_366_29 * n + longitude)
        var hourAngle = normalize(sidereal - rightAscension / rad)
        if hourAngle > 180 {
            hourAngle -= 360
        }
        let h = hourAngle * rad
        let lat = latitude * rad
        let altitude = asin(sin(lat) * sin(declination) + cos(lat) * cos(declination) * cos(h))
        let azimuth = atan2(-sin(h), tan(declination) * cos(lat) - sin(lat) * cos(h))
        return Position(altitude: altitude / rad, azimuth: normalize(azimuth / rad), hourAngle: hourAngle)
    }

    private static func normalize(_ degrees: Double) -> Double {
        let value = degrees.truncatingRemainder(dividingBy: 360)
        return value < 0 ? value + 360 : value
    }
}

extension Astronomy {
    /// Sunrise and sunset on the local day that starts at `dayStart`, found by scanning the sun's altitude.
    /// Nil when the sun does not cross the horizon that day (polar day or night).
    static func sunTimes(dayStart: Date, latitude: Double, longitude: Double) -> (rise: Date?, set: Date?) {
        let threshold = -0.833
        var rise: Date?
        var set: Date?
        let step: TimeInterval = 600
        var previous = sun(at: dayStart, latitude: latitude, longitude: longitude).altitude
        var time = dayStart
        while time < dayStart.addingTimeInterval(86400) {
            let next = time.addingTimeInterval(step)
            let altitude = sun(at: next, latitude: latitude, longitude: longitude).altitude
            if (previous - threshold) * (altitude - threshold) < 0 {
                let fraction = (threshold - previous) / (altitude - previous)
                let crossing = time.addingTimeInterval(step * fraction)
                if altitude > previous {
                    rise = rise ?? crossing
                } else {
                    set = set ?? crossing
                }
            }
            previous = altitude
            time = next
        }
        return (rise, set)
    }
}
