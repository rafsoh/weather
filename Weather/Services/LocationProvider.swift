import CoreLocation
import Foundation

/// Finds the device's location once per launch (and when asked), then names it.
@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    static let shared = LocationProvider()

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var lastResolved: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var isDenied: Bool {
        let status = manager.authorizationStatus
        return status == .denied || status == .restricted
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            let status = self.manager.authorizationStatus
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in await self.resolve(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    private func resolve(_ location: CLLocation) async {
        if let lastResolved, lastResolved.distance(from: location) < 1_000 { return }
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
