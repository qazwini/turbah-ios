import Foundation

/// Great-circle math for finding the Qibla.
///
/// The Qibla is the *initial bearing* of the great circle (shortest path over the earth's
/// surface) from the user to the destination, measured clockwise from true north.
nonisolated enum QiblaCalculator {
    /// Mean earth radius in meters (IUGG).
    static let earthRadius: Double = 6_371_008.8

    /// Initial great-circle bearing from `origin` to `destination`, in degrees `[0, 360)` from true north.
    static func bearing(from origin: GeoCoordinate, to destination: GeoCoordinate) -> Double {
        let φ1 = AngleMath.radians(origin.latitude)
        let φ2 = AngleMath.radians(destination.latitude)
        let Δλ = AngleMath.radians(destination.longitude - origin.longitude)

        let y = sin(Δλ) * cos(φ2)
        let x = cos(φ1) * sin(φ2) - sin(φ1) * cos(φ2) * cos(Δλ)
        return AngleMath.normalized(AngleMath.degrees(atan2(y, x)))
    }

    /// Great-circle (haversine) distance from `origin` to `destination`, in meters.
    static func distance(from origin: GeoCoordinate, to destination: GeoCoordinate) -> Double {
        let φ1 = AngleMath.radians(origin.latitude)
        let φ2 = AngleMath.radians(destination.latitude)
        let Δφ = φ2 - φ1
        let Δλ = AngleMath.radians(destination.longitude - origin.longitude)

        let a = sin(Δφ / 2) * sin(Δφ / 2) + cos(φ1) * cos(φ2) * sin(Δλ / 2) * sin(Δλ / 2)
        let c = 2 * atan2(a.squareRoot(), (1 - a).squareRoot())
        return earthRadius * c
    }
}
