// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Testing
@testable import Weather

struct AstronomyTests {
    private let sanFrancisco = (latitude: 37.7749, longitude: -122.4194)

    private func date(_ hour: Double) -> Date {
        // 10 December 2026, hours in UTC.
        Date(timeIntervalSince1970: 1_796_860_800 + hour * 3600)
    }

    @Test func sunIsHighAtMiddayInSanFrancisco() {
        let sun = Astronomy.sun(at: date(21), latitude: sanFrancisco.latitude, longitude: sanFrancisco.longitude)
        #expect(abs(sun.altitude - 27.8) < 0.5)
        #expect(sun.azimuth > 185 && sun.azimuth < 205)
    }

    @Test func sunIsBelowTheHorizonBeforeSunrise() {
        let sun = Astronomy.sun(at: date(15), latitude: sanFrancisco.latitude, longitude: sanFrancisco.longitude)
        #expect(sun.altitude < 0 && sun.altitude > -6)
    }

    @Test func sunriseComesBeforeSunset() throws {
        // Local midnight in San Francisco is 08:00 UTC.
        let times = Astronomy.sunTimes(dayStart: date(8), latitude: sanFrancisco.latitude, longitude: sanFrancisco.longitude)
        let rise = try #require(times.rise)
        let set = try #require(times.set)
        #expect(rise < set)
        let daylightHours = set.timeIntervalSince(rise) / 3600
        #expect(daylightHours > 9 && daylightHours < 10.2)
    }

    @Test func polarNightHasNoSunrise() {
        let times = Astronomy.sunTimes(dayStart: date(0), latitude: 78.2, longitude: 15.6)
        #expect(times.rise == nil && times.set == nil)
    }

    @Test func moonPhaseStaysInRange() {
        for day in 0 ..< 30 {
            let phase = Astronomy.moonPhase(at: date(Double(day) * 24))
            #expect(phase >= 0 && phase < 1)
        }
    }
}
