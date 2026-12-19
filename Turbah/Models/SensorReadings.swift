import Foundation

/// A location fix, decoupled from `CLLocation` so it is a plain value that's easy to test.
nonisolated struct LocationReading: Equatable, Sendable {
    var coordinate: GeoCoordinate
    /// Horizontal accuracy radius in meters.
    var horizontalAccuracy: Double
}

/// A compass reading, decoupled from `CLHeading`.
nonisolated struct HeadingReading: Equatable, Sendable {
    /// Heading relative to true north in degrees, or `nil` if unavailable
    /// (CoreLocation needs a location fix to compute true north).
    var trueHeading: Double?
    /// Heading relative to magnetic north in degrees.
    var magneticHeading: Double
    /// Maximum deviation in degrees, or a negative value if the heading is invalid.
    var accuracy: Double
    var timestamp: Date
    /// `true` when the heading comes from Core Motion's gyro-fused attitude rather than straight
    /// from the compass. It arrives at display rate and is already smooth, so it should be shown
    /// as is, without further smoothing or animation (which only add lag).
    var isGyroStabilized = false

    /// The best available heading: true north when available, otherwise magnetic.
    var bestHeading: Double { trueHeading ?? magneticHeading }

    /// Accuracy (°) worse than this means the compass needs calibrating or is being disturbed.
    /// iOS routinely reports 20–35° in normal use, so this is deliberately lenient.
    static let lowAccuracyThreshold: Double = 40

    /// `true` when the compass needs calibrating or is being disturbed by interference.
    var isAccuracyLow: Bool { accuracy < 0 || accuracy > Self.lowAccuracyThreshold }
}

/// Simplified location authorization status.
nonisolated enum LocationAuthorization: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted
}
