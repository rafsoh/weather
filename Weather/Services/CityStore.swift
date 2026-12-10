// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import CoreLocation
import Foundation
import Observation

/// Saved cities, their forecasts, and the shared moment the whole app is showing.
@MainActor
@Observable
final class CityStore {
    static let shared = CityStore()

    private(set) var cities: [City] = []
    private(set) var forecasts: [UUID: Forecast] = [:]
    private(set) var loading: Set<UUID> = []
    private(set) var failed: Set<UUID> = []

    /// Set by launch arguments for previews, screenshots and design review. Nothing is saved in demo mode.
    let demo: DemoConfiguration?

    var usesCurrentLocation: Bool {
        didSet {
            UserDefaults.standard.set(usesCurrentLocation, forKey: Keys.usesLocation)
            if usesCurrentLocation {
                LocationProvider.shared.request()
            } else {
                cities.removeAll { $0.isCurrentLocation }
                save()
            }
        }
    }

    var unit: TemperatureUnit {
        didSet { UserDefaults.standard.set(unit.rawValue, forKey: Keys.unit) }
    }

    private enum Keys {
        static let cities = "cities.v1"
        static let usesLocation = "usesCurrentLocation"
        static let unit = "temperatureUnit"
    }

    private static let staleAfter: TimeInterval = 15 * 60

    init() {
        let defaults = UserDefaults.standard
        demo = DemoConfiguration.fromLaunchArguments()
        unit = defaults.string(forKey: Keys.unit).flatMap(TemperatureUnit.init(rawValue:)) ?? .localeDefault
        usesCurrentLocation = defaults.object(forKey: Keys.usesLocation) as? Bool ?? false

        if let demo {
            let sample = SampleData.cities(count: demo.cityCount)
            cities = sample.map(\.city)
            for entry in sample {
                forecasts[entry.city.id] = SampleData.forecast(for: entry.city, scenario: entry.scenario, now: demo.now)
            }
            return
        }

        if let data = defaults.data(forKey: Keys.cities),
           let saved = try? JSONDecoder().decode([City].self, from: data) {
            cities = saved
        }
        forecasts = ForecastCache.load()
    }

    /// The moment "now" stands for. Demo mode can pin it so screenshots are repeatable.
    func now() -> Date {
        demo?.now ?? Date()
    }

    // MARK: Editing

    func add(_ city: City) {
        guard !cities.contains(where: { $0.isNear(city) && $0.isCurrentLocation == city.isCurrentLocation }) else { return }
        cities.append(city)
        save()
        Task { await refresh(city) }
    }

    func remove(_ id: UUID) {
        if cities.first(where: { $0.id == id })?.isCurrentLocation == true {
            usesCurrentLocation = false
            return
        }
        cities.removeAll { $0.id == id }
        forecasts[id] = nil
        save()
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        cities.move(fromOffsets: source, toOffset: destination)
        save()
    }

    /// Moves a city to the top, where it opens first.
    func makeFirst(_ id: UUID) {
        guard let index = cities.firstIndex(where: { $0.id == id }), index > 0 else { return }
        let city = cities.remove(at: index)
        cities.insert(city, at: 0)
        save()
    }

    /// Adds or updates the city that follows the device's location. It always sits first.
    func updateCurrentLocation(latitude: Double, longitude: Double, name: String, region: String, timeZoneID: String?) {
        guard usesCurrentLocation, demo == nil else { return }
        if let index = cities.firstIndex(where: { $0.isCurrentLocation }) {
            var city = cities[index]
            let moved = !city.isNear(City(name: "", region: "", latitude: latitude, longitude: longitude, timeZoneID: ""))
            city.name = name
            city.region = region
            city.latitude = latitude
            city.longitude = longitude
            if let timeZoneID {
                city.timeZoneID = timeZoneID
            }
            cities[index] = city
            save()
            if moved {
                Task { await refresh(city, force: true) }
            }
        } else {
            let city = City(
                name: name, region: region, latitude: latitude, longitude: longitude,
                timeZoneID: timeZoneID ?? TimeZone.current.identifier, isCurrentLocation: true
            )
            cities.insert(city, at: 0)
            save()
            Task { await refresh(city) }
        }
    }

    // MARK: Forecasts

    func refreshAll(force: Bool = false) async {
        guard demo == nil else { return }
        await withTaskGroup(of: Void.self) { group in
            for city in cities {
                group.addTask { await self.refresh(city, force: force) }
            }
        }
        ForecastCache.save(forecasts)
    }

    func refresh(_ city: City, force: Bool = false) async {
        guard demo == nil, !loading.contains(city.id) else { return }
        if !force, let existing = forecasts[city.id], Date().timeIntervalSince(existing.fetchedAt) < Self.staleAfter {
            return
        }
        loading.insert(city.id)
        defer { loading.remove(city.id) }
        do {
            let forecast = try await WeatherService.forecast(latitude: city.latitude, longitude: city.longitude)
            forecasts[city.id] = forecast
            failed.remove(city.id)
            if let index = cities.firstIndex(where: { $0.id == city.id }), cities[index].timeZoneID != forecast.timeZoneID {
                cities[index].timeZoneID = forecast.timeZoneID
                save()
            }
            ForecastCache.save(forecasts)
        } catch {
            failed.insert(city.id)
        }
    }

    private func save() {
        guard demo == nil, let data = try? JSONEncoder().encode(cities) else { return }
        UserDefaults.standard.set(data, forKey: Keys.cities)
    }
}

/// Last forecasts on disk, so the app opens with a full sky even before the network answers.
enum ForecastCache {
    private static var url: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("forecasts.v1.json")
    }

    static func load() -> [UUID: Forecast] {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([UUID: Forecast].self, from: data) else { return [:] }
        return decoded
    }

    static func save(_ forecasts: [UUID: Forecast]) {
        guard let data = try? JSONEncoder().encode(forecasts) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// Launch arguments for design review and CI screenshots, for example
/// `-demoCities 5 -demoDate 1765400000 -demoOffsetHours 8 -demoSelected 2 -demoDetail 1`.
struct DemoConfiguration {
    var cityCount: Int
    var now: Date
    var offsetHours: Double
    var selected: Int
    var opensDetail: Bool

    static func fromLaunchArguments() -> DemoConfiguration? {
        let defaults = UserDefaults.standard
        let count = defaults.integer(forKey: "demoCities")
        guard count > 0 else { return nil }
        let timestamp = defaults.double(forKey: "demoDate")
        return DemoConfiguration(
            cityCount: min(count, 10),
            now: timestamp > 0 ? Date(timeIntervalSince1970: timestamp) : Date(),
            offsetHours: defaults.double(forKey: "demoOffsetHours"),
            selected: defaults.integer(forKey: "demoSelected"),
            opensDetail: defaults.bool(forKey: "demoDetail")
        )
    }
}
