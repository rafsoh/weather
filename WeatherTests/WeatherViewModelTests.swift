// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Weather

@MainActor
final class WeatherViewModelTests: XCTestCase {
    private let locale = Locale(identifier: "en_US_POSIX")

    func testRoundsTemperatureToWholeDegrees() {
        XCTAssertEqual(WeatherFormatting.temperature(14.6), "15°")
        XCTAssertEqual(WeatherFormatting.temperature(14.4), "14°")
        XCTAssertEqual(WeatherFormatting.temperature(14.5), "15°")
        XCTAssertEqual(WeatherFormatting.temperature(-0.5), "-1°")
        XCTAssertEqual(WeatherFormatting.temperature(-1.6), "-2°")
        XCTAssertEqual(WeatherFormatting.temperature(0), "0°")
    }

    func testFormatsHourOnATwelveHourClock() throws {
        let timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let afternoon = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 13))
        )
        let midnight = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 0))
        )

        XCTAssertEqual(WeatherFormatting.hour(afternoon, timeZone: timeZone, locale: locale), "1 PM")
        XCTAssertEqual(WeatherFormatting.hour(midnight, timeZone: timeZone, locale: locale), "12 AM")
    }

    func testLoadFormatsTheSampleForecast() async {
        let model = WeatherViewModel(
            service: MockWeatherService(),
            location: .sanFrancisco,
            locale: locale
        )

        await model.load()

        let city = await model.cityName
        let temperature = await model.temperatureText
        let accessibility = await model.temperatureAccessibilityLabel
        let symbol = await model.conditionSymbolName
        let label = await model.conditionLabel
        let showsSample = await model.showsSampleNotice
        let hourly = await model.hourly
        let error = await model.errorMessage

        XCTAssertEqual(city, "San Francisco")
        XCTAssertEqual(temperature, "16°")
        XCTAssertEqual(accessibility, "16 degrees Celsius")
        XCTAssertEqual(symbol, "cloud.sun.fill")
        XCTAssertEqual(label, "Partly cloudy")
        XCTAssertTrue(showsSample)
        XCTAssertEqual(WeatherViewModel.sampleBadge, "Sample data")
        XCTAssertNil(error)
        XCTAssertEqual(
            hourly.map(\.timeText),
            ["1 PM", "2 PM", "3 PM", "4 PM", "5 PM", "6 PM"]
        )
        XCTAssertEqual(hourly.map(\.temperatureText), ["16°", "17°", "16°", "16°", "15°", "14°"])
        XCTAssertEqual(hourly.first?.symbolName, "cloud.sun.fill")
    }

    func testHourlyRowSkipsEarlierHoursAndCapsTheLength() async throws {
        let snapshot = try makeSnapshot(
            temperature: 14.6,
            isSample: false,
            hours: Array(12 ... 19),
            observedHour: 13
        )
        let model = WeatherViewModel(
            service: FixedWeatherService(snapshot: snapshot),
            locale: locale
        )

        await model.load()

        let hourly = await model.hourly
        let showsSample = await model.showsSampleNotice
        let temperature = await model.temperatureText
        XCTAssertEqual(hourly.map(\.timeText), ["1 PM", "2 PM", "3 PM", "4 PM", "5 PM", "6 PM"])
        XCTAssertEqual(hourly.map(\.temperatureText), ["13°", "14°", "15°", "16°", "17°", "18°"])
        XCTAssertFalse(showsSample)
        XCTAssertEqual(temperature, "15°")
    }

    func testMockAlwaysLabelsItsForecastAsSample() async throws {
        var snapshot = try makeSnapshot(
            temperature: 20,
            isSample: false,
            hours: [13],
            observedHour: 13
        )
        snapshot.locationName = "Should be replaced"
        let service = MockWeatherService(snapshot: snapshot)
        let loaded = try await service.currentWeather(for: .sanFrancisco)

        XCTAssertTrue(loaded.isSample)
        XCTAssertEqual(loaded.locationName, "San Francisco")
    }

    func testLoadExplainsThatLiveForecastsAreUnavailable() async {
        let model = WeatherViewModel(service: UnavailableWeatherService(), locale: locale)
        await model.load()

        let message = await model.errorMessage
        let snapshot = await model.snapshot
        XCTAssertNil(snapshot)
        XCTAssertEqual(message, WeatherViewModel.unavailableMessage)
    }

    func testLoadReportsAGenericFailure() async {
        let model = WeatherViewModel(service: FailingWeatherService(), locale: locale)
        await model.load()

        let message = await model.errorMessage
        XCTAssertEqual(message, WeatherViewModel.loadFailedMessage)
    }

    private func makeSnapshot(
        temperature: Double,
        isSample: Bool,
        hours: [Int],
        observedHour: Int
    ) throws -> WeatherSnapshot {
        let timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        func date(_ hour: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: hour)))
        }
        return try WeatherSnapshot(
            locationName: "Ignored",
            temperatureCelsius: temperature,
            condition: .rain,
            observedAt: date(observedHour),
            timeZone: timeZone,
            hourly: hours.map { hour in
                try HourlyReading(
                    time: date(hour),
                    temperatureCelsius: Double(hour),
                    condition: .rain
                )
            },
            isSample: isSample
        )
    }
}

private struct FixedWeatherService: WeatherService {
    var snapshot: WeatherSnapshot

    func currentWeather(for location: WeatherLocation) async throws -> WeatherSnapshot {
        var snapshot = snapshot
        snapshot.locationName = location.name
        return snapshot
    }
}

private struct UnavailableWeatherService: WeatherService {
    func currentWeather(for _: WeatherLocation) async throws -> WeatherSnapshot {
        throw WeatherServiceError.notImplemented
    }
}

private struct FailingWeatherService: WeatherService {
    func currentWeather(for _: WeatherLocation) async throws -> WeatherSnapshot {
        throw WeatherServiceError.malformedForecast
    }
}
