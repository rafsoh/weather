// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import CoreGraphics
import Foundation
import Testing
@testable import Weather

struct BandLayoutTests {
    @Test func oneCityFillsTheScreen() {
        #expect(BandLayout.heights(count: 1, selected: 0, available: 700) == [700])
    }

    @Test(arguments: [2, 3, 5])
    func fewCitiesFitExactly(count: Int) {
        let heights = BandLayout.heights(count: count, selected: 1, available: 700)
        #expect(abs(heights.reduce(0, +) - 700) < 0.001)
        #expect(heights[1] == heights.max())
        #expect(heights.allSatisfy { $0 >= BandLayout.minimumCollapsed })
    }

    @Test func manyCitiesKeepAComfortableMinimumAndScroll() {
        let heights = BandLayout.heights(count: 10, selected: 0, available: 700)
        #expect(heights.dropFirst().allSatisfy { $0 == BandLayout.minimumCollapsed })
        #expect(heights[0] >= 700 * 0.42)
        #expect(heights.reduce(0, +) > 700)
    }
}

struct SkyStateTests {
    private func sky(altitude: Double, cloud: Double = 0.1, rain: Double = 0) -> SkyState {
        SkyState.make(
            sunAltitude: altitude, solarHour: 13, moonAltitude: -20, moonPhase: 0.3, moonHour: 3,
            cloudCover: cloud, rain: rain, snow: 0, fog: 0, thunder: 0, wind: 8, seed: 0.3
        )
    }

    /// Text is always white, so every sky has to stay deep enough behind it.
    @Test func whiteTextReadsOnEverySky() {
        for (altitude, cloud, rain) in [(50.0, 0.05, 0.0), (50, 0.5, 0), (30, 1, 0), (30, 1, 0.6), (2, 0.5, 0), (-40, 0.6, 0)] {
            #expect(sky(altitude: altitude, cloud: cloud, rain: rain).whiteContrast(atY: 0.3) > 2.0)
        }
    }

    @Test func nightSkiesAreDeep() {
        #expect(sky(altitude: -40).whiteContrast(atY: 0.4) > 10)
    }

    @Test func starsOnlyAtNight() {
        #expect(sky(altitude: 30).sun.w == 0)
        #expect(sky(altitude: -30).sun.w > 0.5)
        #expect(sky(altitude: -30, cloud: 1).sun.w < 0.1)
    }

    @Test func highSunStaysInsideTheBand() {
        for altitude in stride(from: 1.0, through: 90, by: 5) {
            let y = SkyState.skyHeight(Float(altitude))
            #expect(y > 0.1 && y < 1)
        }
    }
}

struct UnitTests {
    @Test func formatsTemperatures() {
        #expect(TemperatureUnit.celsius.format(16.6) == "17°")
        #expect(TemperatureUnit.fahrenheit.format(20) == "68°")
        #expect(TemperatureUnit.celsius.formatDelta(-2.4) == "−2°")
        #expect(TemperatureUnit.celsius.formatDelta(0.2) == "±0°")
    }

    @Test func compassPoints() {
        #expect(Compass.point(0) == "N")
        #expect(Compass.point(350) == "N")
        #expect(Compass.point(225) == "SW")
    }

    @Test func conditionsFromWMOCodes() {
        #expect(Condition(wmo: 0) == .clear)
        #expect(Condition(wmo: 65) == .heavyRain)
        #expect(Condition(wmo: 75) == .heavySnow)
        #expect(Condition(wmo: 99) == .thunderstorm)
    }
}

@MainActor
struct SummaryTests {
    private let now = Date(timeIntervalSince1970: 1_796_937_000)

    private func sample(_ name: String) throws -> (City, Forecast) {
        let entry = try #require(SampleData.all.first { $0.city.name == name })
        return (entry.city, SampleData.forecast(for: entry.city, scenario: entry.scenario, now: now))
    }

    @Test func rainNowSaysWhenItStops() throws {
        let (_, forecast) = try sample("London")
        #expect(Summary.line(for: forecast, at: now, unit: .celsius).hasPrefix("Rain until"))
    }

    @Test func dryDaysMentionWhatIsComing() throws {
        let (_, forecast) = try sample("San Francisco")
        let line = Summary.line(for: forecast, at: now, unit: .celsius)
        #expect(line.contains("Fog"))
    }

    @Test func sampleForecastsCoverTenDays() {
        for entry in SampleData.all {
            let forecast = SampleData.forecast(for: entry.city, scenario: entry.scenario, now: now)
            #expect(forecast.daily.count >= 9)
            #expect(forecast.changeSinceYesterday(at: now) != nil)
        }
    }
}
