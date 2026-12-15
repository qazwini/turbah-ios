import ARKit
import AVFoundation
import ComposableArchitecture
import Foundation

/// The AR scene as a TCA dependency. The live value drives the shared `ARSceneController`.
@DependencyClient
nonisolated struct ARSceneClient: Sendable {
    var isSupported: @Sendable () -> Bool = { false }
    var cameraAuthorization: @Sendable () -> CameraAuthorization = { .notDetermined }
    var requestCameraAccess: @Sendable () async -> Bool = { false }
    /// Starts (or resumes) the AR session.
    var start: @Sendable () async -> Void
    /// Pauses the AR session, e.g. when the tab is hidden.
    var pause: @Sendable () async -> Void
    /// Resets tracking and places the turbah again from scratch.
    var restart: @Sendable () async -> Void
    var events: @Sendable () async -> AsyncStream<ARSceneEvent> = { .finished }
    var updateHeading: @Sendable (HeadingReading) async -> Void
    var updateTarget: @Sendable (ARPlacementTarget?) async -> Void
}

extension ARSceneClient: DependencyKey {
    static var liveValue: ARSceneClient {
        ARSceneClient(
            isSupported: { ARWorldTrackingConfiguration.isSupported },
            cameraAuthorization: {
                switch AVCaptureDevice.authorizationStatus(for: .video) {
                case .notDetermined: .notDetermined
                case .authorized: .authorized
                case .denied, .restricted: .denied
                @unknown default: .denied
                }
            },
            requestCameraAccess: { await AVCaptureDevice.requestAccess(for: .video) },
            start: { await ARSceneController.shared.start() },
            pause: { await ARSceneController.shared.pause() },
            restart: { await ARSceneController.shared.restart() },
            events: { await ARSceneController.shared.subscribe() },
            updateHeading: { await ARSceneController.shared.updateHeading($0) },
            updateTarget: { await ARSceneController.shared.updateTarget($0) }
        )
    }

    /// Previews can't run ARKit; report "unsupported" so the fallback UI renders.
    static let previewValue = ARSceneClient(
        isSupported: { false },
        cameraAuthorization: { .authorized },
        requestCameraAccess: { true },
        start: {},
        pause: {},
        restart: {},
        events: { .finished },
        updateHeading: { _ in },
        updateTarget: { _ in }
    )

    static let testValue = ARSceneClient()
}

nonisolated extension DependencyValues {
    var arSceneClient: ARSceneClient {
        get { self[ARSceneClient.self] }
        set { self[ARSceneClient.self] = newValue }
    }
}
