import Foundation

extension LocationClient {
    /// A fake sensor source for previews, the simulator (which has no compass), and screenshots.
    ///
    /// The heading slowly sweeps back and forth across the Qibla so every visual state —
    /// turning, aligning, the ripple — can be seen without a device.
    ///
    /// - Parameters:
    ///   - location: Where the simulated user is. Defaults to Dearborn, Michigan.
    ///   - fixedHeading: Pins the heading to a constant value instead of sweeping.
    static func simulated(
        location: GeoCoordinate = GeoCoordinate(latitude: 42.3223, longitude: -83.1763),
        fixedHeading: Double? = nil
    ) -> LocationClient {
        LocationClient(
            isHeadingAvailable: { true },
            requestAuthorization: {},
            events: {
                AsyncStream { continuation in
                    let task = Task {
                        continuation.yield(.authorizationChanged(.authorized))
                        try? await Task.sleep(for: .milliseconds(400))
                        continuation.yield(.location(LocationReading(coordinate: location, horizontalAccuracy: 10)))

                        let qibla = QiblaCalculator.bearing(from: location, to: SacredSite.kaaba.coordinate)
                        let start = Date.now
                        while !Task.isCancelled {
                            let elapsed = Date.now.timeIntervalSince(start)
                            let heading = fixedHeading ?? Self.sweep(around: qibla, elapsed: elapsed)
                            continuation.yield(.heading(HeadingReading(
                                trueHeading: AngleMath.normalized(heading + .random(in: -0.6...0.6)),
                                magneticHeading: AngleMath.normalized(heading + 7),
                                accuracy: 10,
                                timestamp: .now
                            )))
                            try? await Task.sleep(for: .milliseconds(33))
                        }
                        continuation.finish()
                    }
                    continuation.onTermination = { _ in task.cancel() }
                }
            }
        )
    }

    /// Sweeps ±70° around `center`, lingering near it so alignment is visible.
    nonisolated private static func sweep(around center: Double, elapsed: TimeInterval) -> Double {
        let phase = elapsed * 0.35
        return center - 70 * cos(phase) * abs(cos(phase * 0.5))
    }
}
