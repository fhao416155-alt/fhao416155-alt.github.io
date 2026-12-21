import CoreLocation
import Foundation

/// Location for "nearby campsites". Asks for When-In-Use permission only when the user opens the nearby tab.
@MainActor
final class CampsiteLocator: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State: Equatable {
        case idle
        case locating
        case located
        case denied
        case failed
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var location: CLLocation?

    private let manager = CLLocationManager()
    private var demoLocationActive = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func start() {
        #if DEBUG
        // Simulator screenshots only: fixed demo location, never set in normal use.
        if let raw = ProcessInfo.processInfo.environment["CAMP_DEMO_LOCATION"] {
            let parts = raw.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            if parts.count == 2 {
                demoLocationActive = true
                location = CLLocation(latitude: parts[0], longitude: parts[1])
                state = .located
                return
            }
        }
        #endif
        switch manager.authorizationStatus {
        case .notDetermined:
            state = .locating
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            state = .locating
            if let cached = manager.location, abs(cached.timestamp.timeIntervalSinceNow) < 1800 {
                location = cached
                state = .located
            }
            manager.requestLocation()
        default:
            state = .denied
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            if self.demoLocationActive { return }
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                if self.state == .locating || self.state == .denied {
                    self.state = .locating
                    self.manager.requestLocation()
                }
            case .denied, .restricted:
                self.state = .denied
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in
            if self.demoLocationActive { return }
            self.location = last
            self.state = .located
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            if self.location == nil { self.state = .failed }
        }
    }
}
