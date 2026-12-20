import CoreLocation
import CoreMotion
import Foundation

/// Owns the app's single `CLLocationManager` and fans its updates out to any number of
/// `AsyncStream` subscribers.
@MainActor
final class LocationManagerBridge: NSObject {
    static let shared = LocationManagerBridge()

    nonisolated static var isHeadingAvailable: Bool { CLLocationManager.headingAvailable() }

    private let manager = CLLocationManager()
    /// Gyro-fused attitude, for a heading that updates every frame with no smoothing lag. The
    /// compass alone (`CLHeading`) updates less often and jitters, so it had to be smoothed and
    /// animated, which left the dial trailing the phone.
    private let motion = CMMotionManager()
    /// The latest compass reading, kept for its accuracy and declination while Core Motion
    /// supplies the heading itself.
    private var lastCompassHeading: CLHeading?
    /// When Core Motion last produced a heading; the compass heading is used if it goes quiet.
    private var lastMotionHeadingDate: Date?
    private var subscribers: [UUID: AsyncStream<LocationEvent>.Continuation] = [:]
    private var lastLocation: LocationReading?
    private var lastHeading: HeadingReading?

    /// Which device edge is at the top of the screen. The heading is measured along it, so the
    /// compass stays right when an iPad's interface rotates.
    var screenEdgeUp: ScreenEdgeUp = .top {
        didSet {
            guard screenEdgeUp != oldValue else { return }
            manager.headingOrientation = Self.headingOrientation(for: screenEdgeUp)
        }
    }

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
                startMotionUpdates()
            }
        } else {
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
            motion.stopDeviceMotionUpdates()
            lastMotionHeadingDate = nil
        }
    }

    private func startMotionUpdates() {
        let frame = CMAttitudeReferenceFrame.xTrueNorthZVertical
        guard motion.isDeviceMotionAvailable,
              !motion.isDeviceMotionActive,
              CMMotionManager.availableAttitudeReferenceFrames().contains(frame)
        else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 60.0
        motion.startDeviceMotionUpdates(using: frame, to: .main) { deviceMotion, _ in
            guard let deviceMotion else { return }
            MainActor.assumeIsolated {
                let bridge = LocationManagerBridge.shared
                let heading = Self.heading(from: deviceMotion.attitude.rotationMatrix, edgeUp: bridge.screenEdgeUp)
                bridge.motionHeadingUpdated(heading)
            }
        }
    }

    private func motionHeadingUpdated(_ heading: Double?) {
        guard let heading, let compass = lastCompassHeading, compass.trueHeading >= 0 else { return }
        lastMotionHeadingDate = .now
        let declination = compass.trueHeading - compass.magneticHeading
        let reading = HeadingReading(
            trueHeading: AngleMath.normalized(heading),
            magneticHeading: AngleMath.normalized(heading - declination),
            accuracy: compass.headingAccuracy,
            timestamp: .now,
            isGyroStabilized: true
        )
        lastHeading = reading
        broadcast(.heading(reading))
    }

    /// The direction the phone points, in degrees clockwise from true north, from an attitude in
    /// the `xTrueNorthZVertical` frame (x north, y west, z up).
    ///
    /// The rotation matrix's rows are the device's axes in that frame. Lying flat, the phone
    /// points where the screen's top edge does (`edgeUp`; +y in portrait); held upright, where its
    /// back camera (−z) does. Tilting the phone up swings one into the other, and their horizontal
    /// parts point the same way, so summing them gives a heading that holds steady at any tilt.
    /// Returns `nil` if the phone is in a pose with no clear direction.
    nonisolated static func heading(from m: CMRotationMatrix, edgeUp: ScreenEdgeUp = .top) -> Double? {
        let (upNorth, upWest): (Double, Double) = switch edgeUp {
        case .top: (m.m21, m.m22)
        case .right: (m.m11, m.m12)
        case .bottom: (-m.m21, -m.m22)
        case .left: (-m.m11, -m.m12)
        }
        let north = upNorth - m.m31
        let west = upWest - m.m32
        guard north * north + west * west > 1e-4 else { return nil }
        return AngleMath.normalized(atan2(-west, north) * 180 / .pi)
    }

    private static func headingOrientation(for edgeUp: ScreenEdgeUp) -> CLDeviceOrientation {
        switch edgeUp {
        case .top: .portrait
        // Core Location names device orientations: right edge up is "landscape left".
        case .right: .landscapeLeft
        case .bottom: .portraitUpsideDown
        case .left: .landscapeRight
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
        lastCompassHeading = newHeading
        // While Core Motion is supplying the heading, the compass only provides accuracy and
        // declination; fall back to it if motion goes quiet.
        if let lastMotionHeadingDate, Date.now.timeIntervalSince(lastMotionHeadingDate) < 0.5 {
            return
        }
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
