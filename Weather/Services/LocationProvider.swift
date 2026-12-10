import CoreLocation
import Foundation
import Observation

/// Finds the device's location once per launch (and when asked), then names it.
@MainActor
@Observable
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    static let shared = LocationProvider()

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let geocoder = CLGeocoder()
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

    var isDenied: Bool { authorization == .denied || authorization == .restricted }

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
                if self.isLocating || CityStore.shared.usesCurrentLocation { self.manager.requestLocation() }
            case .denied, .restricted:
                self.isLocating = false
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in await self.resolve(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.isLocating = false }
    }

    private func resolve(_ location: CLLocation) async {
        defer { isLocating = false }
        if let lastResolved, lastResolved.distance(from: location) < 1_000, CityStore.shared.cities.contains(where: \.isCurrentLocation) { return }
        lastResolved = location
        let placemark = try? await geocoder.reverseGeocodeLocation(location).first
        let name = placemark?.locality ?? placemark?.subAdministrativeArea ?? placemark?.name ?? "Current Location"
        let region = [placemark?.administrativeArea, placemark?.country].compactMap { $0 }.joined(separator: ", ")
        CityStore.shared.updateCurrentLocation(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            name: name,
            region: region,
            timeZoneID: placemark?.timeZone?.identifier
        )
    }
}
