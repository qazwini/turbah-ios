import ComposableArchitecture
import Foundation

/// A snapshot of the AR scene's state, published by `ARSceneController`.
nonisolated struct ARSceneStatus: Equatable, Sendable {
    enum Tracking: Equatable, Sendable {
        case notAvailable
        case initializing
        case relocalizing
        case excessiveMotion
        case insufficientFeatures
        case normal
    }

    enum Phase: Equatable, Sendable {
        /// No location yet, so the bearing to the target is unknown.
        case waitingForLocation
        /// No horizontal surface has been detected yet.
        case findingFloor
        /// The user needs to turn to face the target before calibration starts.
        case facingTarget
        /// Collecting compass samples to lock true north into the AR world.
        case calibrating(progress: Double)
        /// The turbah is on the floor.
        case placed
    }

    var tracking: Tracking = .notAvailable
    var phase: Phase = .findingFloor
    var isCoachingActive = false
    var isCompassAccuracyLow = false
    var isInterrupted = false
    /// Signed horizontal angle (whole degrees) from where the user faces to the turbah, or — before
    /// placement — to the target by compass. Positive is to the right. `nil` when unknown.
    var relativeTargetAngle: Double?
}

@CasePathable
nonisolated enum ARSceneEvent: Equatable, Sendable {
    case status(ARSceneStatus)
    /// The turbah was placed for the first time in this session.
    case placed
    case failed(ARSceneFailure)
}

nonisolated enum ARSceneFailure: Equatable, Sendable {
    case cameraDenied
    case other(String)
}

nonisolated enum CameraAuthorization: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

/// Where the AR scene should put the turbah.
nonisolated struct ARPlacementTarget: Equatable, Sendable {
    /// Bearing to the target, in degrees from true north.
    var bearing: Double
    /// Distance in front of the user, in meters.
    var distance: Double

    /// How far in front of the user the turbah is placed, in meters: about where it would lie
    /// in front of someone standing to pray.
    static let turbahDistance = 0.9
}
