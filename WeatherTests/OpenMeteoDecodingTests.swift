// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Weather

final class OpenMeteoDecodingTests: XCTestCase {
    func testDecodesFixtureIntoSnapshot() throws {
        let data = try fixtureData(named: "open_meteo_forecast.json")
        let forecast = try OpenMeteoForecast.decode(from: data)
        let snapshot = try forecast.makeSnapshot(locationName: "San Francisco")

        XCTAssertEqual(forecast.latitude, 37.7749, accuracy: 0.0001)
        XCTAssertEqual(forecast.longitude, -122.4194, accuracy: 0.0001)
        XCTAssertEqual(snapshot.locationName, "San Francisco")
        XCTAssertEqual(snapshot.temperatureCelsius, 14.6, accuracy: 0.001)
        XCTAssertEqual(snapshot.condition, .partlyCloudy)
        XCTAssertEqual(snapshot.timeZone.identifier, "America/Los_Angeles")
        XCTAssertFalse(snapshot.isSample)
        XCTAssertEqual(snapshot.observedAt, try pacificDate(hour: 13))
        XCTAssertEqual(snapshot.timeZone.secondsFromGMT(for: snapshot.observedAt), -8 * 60 * 60)

        XCTAssertEqual(snapshot.hourly.count, 8)
        XCTAssertEqual(snapshot.hourly[0].time, try pacificDate(hour: 12))
        XCTAssertEqual(snapshot.hourly[0].condition, .cloudy)
        XCTAssertEqual(snapshot.hourly[1].condition, .partlyCloudy)
        XCTAssertEqual(snapshot.hourly[1].temperatureCelsius, 14.6, accuracy: 0.001)
        XCTAssertEqual(snapshot.hourly[3].condition, .rain)
        XCTAssertEqual(snapshot.hourly[5].condition, .snow)
        XCTAssertEqual(snapshot.hourly[6].condition, .fog)
        XCTAssertEqual(snapshot.hourly[7].condition, .clear)
    }

    func testRejectsMismatchedHourlyArrays() throws {
        let json = """
        {
          "latitude": 0,
          "longitude": 0,
          "timezone": "UTC",
          "utc_offset_seconds": 0,
          "current": {
            "time": "2026-12-10T13:00",
            "temperature_2m": 10,
            "weather_code": 0
          },
          "hourly": {
            "time": ["2026-12-10T13:00"],
            "temperature_2m": [10, 11],
            "weather_code": [0]
          }
        }
        """
        let forecast = try OpenMeteoForecast.decode(from: Data(json.utf8))
        XCTAssertThrowsError(try forecast.makeSnapshot(locationName: "Test")) { error in
            XCTAssertEqual(error as? WeatherServiceError, .malformedForecast)
        }
    }

    func testMapsWMOWeatherCodes() {
        let expected: [(Int, WeatherCondition)] = [
            (0, .clear),
            (1, .clear),
            (2, .partlyCloudy),
            (3, .cloudy),
            (45, .fog),
            (51, .drizzle),
            (61, .rain),
            (80, .rain),
            (71, .snow),
            (85, .snow),
            (95, .thunderstorm),
            (999, .unknown),
        ]
        for (code, condition) in expected {
            XCTAssertEqual(WeatherCondition(wmoCode: code), condition, "WMO code \(code)")
        }
    }

    func testForecastURLPointsAtOpenMeteoWithoutAnAPIKey() throws {
        let url = try XCTUnwrap(OpenMeteoWeatherService.makeForecastURL(for: .sanFrancisco))
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "api.open-meteo.com")
        XCTAssertEqual(url.path, "/v1/forecast")

        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value
        }

        XCTAssertEqual(value("latitude"), "37.7749")
        XCTAssertEqual(value("longitude"), "-122.4194")
        XCTAssertEqual(value("current"), "temperature_2m,weather_code")
        XCTAssertEqual(value("hourly"), "temperature_2m,weather_code")
        XCTAssertEqual(value("timezone"), "auto")
        XCTAssertNil(value("apikey"))
        XCTAssertNil(value("api_key"))
    }

    func testLiveServiceDoesNotPerformARequest() async {
        let service = OpenMeteoWeatherService()
        do {
            _ = try await service.currentWeather(for: .sanFrancisco)
            XCTFail("Expected the Open-Meteo placeholder to throw notImplemented")
        } catch WeatherServiceError.notImplemented {
            // The stub stops before any URLSession work.
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testLiveServiceRejectsAnImpossibleLocation() async {
        let service = OpenMeteoWeatherService()
        let location = WeatherLocation(name: "Nowhere", latitude: 91, longitude: 0)
        do {
            _ = try await service.currentWeather(for: location)
            XCTFail("Expected invalidLocation")
        } catch WeatherServiceError.invalidLocation {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    private func fixtureData(named name: String) throws -> Data {
        let stem = URL(fileURLWithPath: name).deletingPathExtension().lastPathComponent
        let bundle = Bundle(for: Self.self)
        let bundled = bundle.url(forResource: stem, withExtension: "json")
            ?? bundle.url(forResource: stem, withExtension: "json", subdirectory: "Fixtures")
        if let bundled {
            return try Data(contentsOf: bundled)
        }
        // Source path, used when the test bundle has not copied the fixture.
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures")
            .appendingPathComponent(name)
        return try Data(contentsOf: source)
    }

    private func pacificDate(hour: Int) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let components = DateComponents(year: 2026, month: 12, day: 10, hour: hour)
        return try XCTUnwrap(calendar.date(from: components))
    }
}
