import Combine
import CoreLocation
import Foundation
import UIKit

/// Unlocks the collection only while the app is in the foreground.
@MainActor
final class CollectionLocationUnlocker: NSObject, ObservableObject, CLLocationManagerDelegate {
    private var manager: CLLocationManager?
    private weak var store: LocalStore?
    private var active = false
    private var resolving = false
    private var generation = 0
    private var lastResolvedLocation: CLLocation?
    private var pendingLocation: CLLocation?

    func activate(store: LocalStore) {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        let env = ProcessInfo.processInfo.environment
        if !args.contains("-UITEST_LOCATION_UNLOCK") {
            if args.contains(where: { $0.hasPrefix("-UITEST_") || $0.hasPrefix("-XCTest") }) ||
                env["XCTestConfigurationFilePath"] != nil ||
                env["XCTestBundlePath"] != nil ||
                env["XCTestSessionIdentifier"] != nil {
                return
            }
        }
        #endif
        self.store = store
        if manager == nil {
            let m = CLLocationManager()
            m.delegate = self
            m.desiredAccuracy = kCLLocationAccuracyKilometer
            m.distanceFilter = 1000
            m.allowsBackgroundLocationUpdates = false
            manager = m
        }
        guard !active else { return }
        active = true
        lastResolvedLocation = nil
        startIfAuthorized(requestPermission: false)
    }

    func requestPermissionForCollection() {
        guard active else { return }
        startIfAuthorized(requestPermission: true)
    }

    func stop() {
        active = false
        generation += 1
        resolving = false
        pendingLocation = nil
        lastResolvedLocation = nil
        manager?.stopUpdatingLocation()
    }

    private func authorized(_ status: CLAuthorizationStatus) -> Bool {
        status == .authorizedWhenInUse || status == .authorizedAlways
    }

    private func startIfAuthorized(requestPermission: Bool) {
        guard active, let manager else { return }
        let status = manager.authorizationStatus
        if authorized(status) {
            manager.startUpdatingLocation()
        } else if status == .notDetermined && requestPermission {
            manager.requestWhenInUseAuthorization()
        } else if status == .denied || status == .restricted {
            manager.stopUpdatingLocation()
            generation += 1
            resolving = false
            pendingLocation = nil
            recordDiagnostic("denied")
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            self?.startIfAuthorized(requestPermission: false)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor [weak self] in
            self?.receive(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.recordDiagnostic("location-error")
        }
    }

    private func receive(_ location: CLLocation) {
        guard active, let manager, authorized(manager.authorizationStatus),
              CLLocationCoordinate2DIsValid(location.coordinate),
              location.horizontalAccuracy >= 0,
              abs(location.timestamp.timeIntervalSinceNow) < 300,
              UIApplication.shared.applicationState != .background else { return }

        if let previous = lastResolvedLocation, previous.distance(from: location) < 1000 {
            return
        }
        if resolving {
            pendingLocation = location
            return
        }
        resolving = true
        let token = generation
        Task { @MainActor [weak self] in
            var result = await GeocodingService.resolveCurrentLocation(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude
            )
            if case .unavailable = result {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, self.active, self.generation == token else { return }
                result = await GeocodingService.resolveCurrentLocation(
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude
                )
            }
            guard let self, self.active, self.generation == token else { return }
            self.resolving = false
            guard let manager = self.manager, self.authorized(manager.authorizationStatus),
                  UIApplication.shared.applicationState != .background else { return }

            switch result {
            case .prefecture(let code):
                self.store?.unlockCollection(forVisitedPrefecture: code)
                self.lastResolvedLocation = location
                self.recordDiagnostic(code)
            case .outsideJapan:
                self.lastResolvedLocation = location
                self.recordDiagnostic("outside-japan")
            case .unavailable:
                self.recordDiagnostic("geocoding-unavailable")
            }

            if let pending = self.pendingLocation {
                self.pendingLocation = nil
                self.receive(pending)
            }
        }
    }

    private func recordDiagnostic(_ result: String) {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-UITEST_LOCATION_UNLOCK") else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("collection_location_log.txt")
        let codes = store?.snapshot.companion.unlocks.map(\.prefectureCode).joined(separator: ",") ?? ""
        let line = "result=\(result) unlocks=\(codes) entries=\(store?.snapshot.entries.count ?? 0) equipped=\(store?.snapshot.companion.equippedAccessoryID ?? "none")\n"
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
        } else {
            try? Data(line.utf8).write(to: url)
        }
        #endif
    }
}
