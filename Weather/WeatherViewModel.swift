// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Observation

@MainActor
@Observable
final class WeatherViewModel {
    nonisolated static let sampleBadge = "Sample data"
    nonisolated static let sampleFooter = "Sample forecast. Not a live observation."
    nonisolated static let unavailableMessage = "Live forecasts are not available yet."
    nonisolated static let loadFailedMessage = "The forecast could not be loaded."

    private let service: any WeatherService
    private let location: WeatherLocation
    private let locale: Locale

    private(set) var snapshot: WeatherSnapshot?
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    init(
        service: any WeatherService,
        location: WeatherLocation = .sanFrancisco,
        locale: Locale = .autoupdatingCurrent
    ) {
        self.service = service
        self.location = location
        self.locale = locale
    }

    var cityName: String {
        snapshot?.locationName ?? location.name
    }

    var temperatureText: String {
        guard let snapshot else {
            return "—"
        }
        return WeatherFormatting.temperature(snapshot.temperatureCelsius)
    }

    var temperatureAccessibilityLabel: String {
        guard let snapshot else {
            return "Temperature unavailable"
        }
        return WeatherFormatting.temperatureAccessibilityLabel(snapshot.temperatureCelsius)
    }

    var conditionSymbolName: String {
        snapshot?.condition.symbolName ?? "cloud.fill"
    }

    var conditionLabel: String {
        snapshot?.condition.label ?? ""
    }

    var showsSampleNotice: Bool {
        snapshot?.isSample == true
    }

    var hourly: [HourlyForecastItem] {
        guard let snapshot else {
            return []
        }
        return WeatherFormatting.hourlyItems(from: snapshot, locale: locale)
    }

    func load() async {
        guard !isLoading else {
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            snapshot = try await service.currentWeather(for: location)
        } catch WeatherServiceError.notImplemented {
            snapshot = nil
            errorMessage = Self.unavailableMessage
        } catch {
            snapshot = nil
            errorMessage = Self.loadFailedMessage
        }
    }
}
