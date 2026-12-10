// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import CoreLocation
import Foundation
import MapKit
import Observation

/// Finds the device's location once per launch (and when asked), then names it.
@MainActor
@Observable
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    static let shared = LocationProvider()

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var lastResolved: CLLocation?

    /// The permission as last reported, so views update when it changes.
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    /// True from asking for a location until it is named, or fails.
    private(set) var isLocating = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        authorization = manager.authorizationStatus
    }

    var isDenied: Bool {
        authorization == .denied || authorization == .restricted
    }

    func request() {
        authorization = manager.authorizationStatus
        switch authorization {
        case .notDetermined:
            isLocating = true
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            isLocating = true
            manager.requestLocation()
        default:
            isLocating = false
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorization = self.manager.authorizationStatus
            switch self.authorization {
            case .authorizedWhenInUse, .authorizedAlways:
                if self.isLocating || CityStore.shared.usesCurrentLocation {
                    self.manager.requestLocation()
                }
            case .denied, .restricted:
                self.isLocating = false
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        Task { @MainActor in
            await self.resolve(CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.isLocating = false }
    }

    private func resolve(_ location: CLLocation) async {
        defer { isLocating = false }
        if let lastResolved, lastResolved.distance(from: location) < 1000, CityStore.shared.cities.contains(where: \.isCurrentLocation) {
            return
        }
        lastResolved = location
        var name = "Current Location"
        var region = ""
        var timeZoneID: String?
        if let request = MKReverseGeocodingRequest(location: location),
           let item = try? await request.mapItems.first {
            name = item.addressRepresentations?.cityName ?? item.name ?? name
            region = item.addressRepresentations?.regionName ?? ""
            timeZoneID = item.timeZone?.identifier
        }
        CityStore.shared.updateCurrentLocation(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            name: name,
            region: region,
            timeZoneID: timeZoneID
        )
    }
}
