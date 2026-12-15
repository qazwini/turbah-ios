import Foundation

/// The single message the AR status card should show, derived from the scene state.
///
/// Kept separate from the view so the priority order is unit-testable.
nonisolated enum ARGuidance: Equatable, Sendable {
    case interrupted
    case needsLocationPermission
    case findingLocation
    case movingTooFast
    case lowDetail
    case initializing
    case calibrateCompass
    case findFloor
    /// Turn this many whole degrees (positive = right) to face the target.
    case faceTarget(degrees: Int)
    case calibrating(progress: Double)
    case placedOffScreen(turnRight: Bool)
    case placedInView

    /// How far (°) the turbah can be off-centre before we tell the user to turn.
    static let inViewThreshold: Double = 30

    /// Which way the edge arrow should point, or `nil` to hide it.
    var edgeArrowPointsRight: Bool? {
        switch self {
        case let .placedOffScreen(turnRight): turnRight
        case let .faceTarget(degrees): degrees > 0
        default: nil
        }
    }

    init(scene: ARSceneStatus, authorization: LocationAuthorization) {
        if scene.isInterrupted {
            self = .interrupted
            return
        }
        if authorization == .denied || authorization == .restricted {
            self = .needsLocationPermission
            return
        }
        switch scene.tracking {
        case .excessiveMotion:
            self = .movingTooFast
            return
        case .insufficientFeatures:
            self = .lowDetail
            return
        case .notAvailable, .initializing, .relocalizing:
            self = .initializing
            return
        case .normal:
            break
        }
        switch scene.phase {
        case .waitingForLocation:
            self = .findingLocation
        case .findingFloor:
            self = .findFloor
        case .facingTarget:
            if let angle = scene.relativeTargetAngle {
                self = .faceTarget(degrees: Int(angle))
            } else {
                // No usable compass reading at all.
                self = .calibrateCompass
            }
        case let .calibrating(progress):
            self = scene.isCompassAccuracyLow ? .calibrateCompass : .calibrating(progress: progress)
        case .placed:
            if let angle = scene.relativeTargetAngle, abs(angle) > Self.inViewThreshold {
                self = .placedOffScreen(turnRight: angle > 0)
            } else {
                self = .placedInView
            }
        }
    }
}
