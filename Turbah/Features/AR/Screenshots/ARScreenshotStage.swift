#if DEBUG
import Foundation

/// A staged AR moment for App Store screenshots, chosen with a launch argument.
///
/// ARKit doesn't run in the simulator, so `Tools/make_screenshots.sh` launches the app with
/// `-TurbahScreenshotAR placed` (or `turn`) and `-TurbahScreenshotFloor <path to a photo>`. The
/// AR tab then draws the real turbah, glow, path and guidance over that photo instead of the
/// camera. Debug builds only.
nonisolated enum ARScreenshotStage: String, Sendable {
    /// The turbah placed on the floor ahead, facing the site.
    case placed
    /// Before placing: the user still has to turn left to face the site.
    case turn

    static var current: ARScreenshotStage? {
        UserDefaults.standard.string(forKey: "TurbahScreenshotAR").flatMap(Self.init(rawValue:))
    }

    /// The floor photo to stand in for the camera.
    static var floorPhotoPath: String? {
        UserDefaults.standard.string(forKey: "TurbahScreenshotFloor")
    }

    var guidance: ARGuidance {
        switch self {
        case .placed: .placedInView
        case .turn: .faceTarget(degrees: -24)
        }
    }
}
#endif
