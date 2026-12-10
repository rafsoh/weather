// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Testing
@testable import Weather

private final class BundleToken {}

struct ForecastDecodingTests {
    private func fixture() throws -> Forecast {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "open_meteo_forecast", withExtension: "json"))
        return try WeatherService.decodeForecast(Data(contentsOf: url))
    }

    @Test func readsTimeZoneHoursAndDays() throws {
        let forecast = try fixture()
        #expect(forecast.timeZoneID == "America/Los_Angeles")
        #expect(forecast.hourly.count == 6)
        #expect(forecast.daily.count == 2)
        #expect(forecast.daily[0].high == 16.0)
        #expect(forecast.daily[0].sunrise == Date(timeIntervalSince1970: 1_796_915_700))
    }

    @Test func currentConditionsTakeObservedValues() throws {
        let current = try fixture().current
        #expect(current.time == Date(timeIntervalSince1970: 1_796_937_000))
        #expect(current.temperature == 14.6)
        #expect(current.weatherCode == 2)
        #expect(current.windSpeed == 12.5)
        #expect(current.isDay)
    }

    @Test func currentConditionsFillTheRestFromTheHourly() throws {
        let current = try fixture().current
        // Not in the current block: blended between 21:00 (71, 9.3) and 22:00 (69, 9.4).
        #expect(current.dewPoint > 9.3 && current.dewPoint < 9.4)
        #expect(current.visibility > 20000 && current.visibility <= 24000)
    }

    @Test func missingHourlyValuesFallBackInsteadOfFailing() throws {
        let forecast = try fixture()
        #expect(forecast.hourly[4].temperature == 0)
        #expect(forecast.hourly[4].apparentTemperature == 13.1)
    }

    @Test func conditionsBlendBetweenHours() throws {
        let forecast = try fixture()
        let halfPast = Date(timeIntervalSince1970: 1_796_932_800 + 2 * 3600 + 1800)
        let point = forecast.conditions(at: halfPast)
        #expect(abs(point.temperature - 15.1) < 0.001)
        #expect(point.windDirection > 280 && point.windDirection < 290)
    }
}
