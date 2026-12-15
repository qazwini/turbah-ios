import CoreLocation
import Foundation

/// Owns the app's single `CLLocationManager` and fans its updates out to any number of
/// `AsyncStream` subscribers.
@MainActor
final class LocationManagerBridge: NSObject {
    static let shared = LocationManagerBridge()

    nonisolated static var isHeadingAvailable: Bool { CLLocationManager.headingAvailable() }

    private let manager = CLLocationManager()
    private var subscribers: [UUID: AsyncStream<LocationEvent>.Continuation] = [:]
    private var lastLocation: LocationReading?
    private var lastHeading: HeadingReading?

    override private init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // The Qibla bearing barely changes over hundreds of meters; don't wake up for tiny moves.
        manager.distanceFilter = 25
        manager.headingFilter = kCLHeadingFilterNone
        manager.headingOrientation = .portrait
        manager.activityType = .other
    }

    func requestAuthorization() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    func subscribe() -> AsyncStream<LocationEvent> {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(
            of: LocationEvent.self,
            bufferingPolicy: .bufferingNewest(8)
        )

        // Replay the latest state so late subscribers render immediately.
        continuation.yield(.authorizationChanged(Self.authorization(from: manager.authorizationStatus)))
        if let lastLocation { continuation.yield(.location(lastLocation)) }
        if let lastHeading { continuation.yield(.heading(lastHeading)) }

        continuation.onTermination = { _ in
            Task { @MainActor in LocationManagerBridge.shared.unsubscribe(id) }
        }
        subscribers[id] = continuation
        updateServices()
        return stream
    }

    private func unsubscribe(_ id: UUID) {
        subscribers[id] = nil
        updateServices()
    }

    private func updateServices() {
        let isAuthorized = Self.authorization(from: manager.authorizationStatus) == .authorized
        if !subscribers.isEmpty && isAuthorized {
            manager.startUpdatingLocation()
            if CLLocationManager.headingAvailable() {
                manager.startUpdatingHeading()
            }
        } else {
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
        }
    }

    private func broadcast(_ event: LocationEvent) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    private static func authorization(from status: CLAuthorizationStatus) -> LocationAuthorization {
        switch status {
        case .notDetermined: .notDetermined
        case .restricted: .restricted
        case .denied: .denied
        case .authorizedAlways, .authorizedWhenInUse: .authorized
        @unknown default: .denied
        }
    }
}

// CLLocationManager delivers delegate callbacks on the thread it was created on — the main thread.
extension LocationManagerBridge: @preconcurrency CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        broadcast(.authorizationChanged(Self.authorization(from: manager.authorizationStatus)))
        updateServices()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last(where: { $0.horizontalAccuracy >= 0 }) else { return }
        let reading = LocationReading(
            coordinate: GeoCoordinate(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude
            ),
            horizontalAccuracy: location.horizontalAccuracy
        )
        lastLocation = reading
        broadcast(.location(reading))
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let reading = HeadingReading(
            trueHeading: newHeading.trueHeading >= 0 ? newHeading.trueHeading : nil,
            magneticHeading: newHeading.magneticHeading,
            accuracy: newHeading.headingAccuracy,
            timestamp: newHeading.timestamp
        )
        lastHeading = reading
        broadcast(.heading(reading))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        // `.locationUnknown` is transient; CoreLocation keeps trying. Denial is reported through
        // the authorization callback, so nothing else needs handling here.
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        // We show our own, less intrusive calibration hint.
        false
    }
}
