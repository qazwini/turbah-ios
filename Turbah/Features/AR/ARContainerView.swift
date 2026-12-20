import ComposableArchitecture
import SwiftUI

/// The AR tab: the camera view with guidance overlaid.
struct ARContainerView: View {
    let store: StoreOf<ARFeature>

    var body: some View {
        Group {
            #if DEBUG
            // App Store screenshots: a staged scene stands in for the camera (see
            // `ARScreenshotStage`).
            if let stage = ARScreenshotStage.current {
                ARStagedView(stage: stage, site: store.site)
            } else {
                ARAvailabilityContent(store: store)
            }
            #else
            ARAvailabilityContent(store: store)
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }

}

/// The AR tab's content for whether AR can run: the live camera, or a notice saying why not.
private struct ARAvailabilityContent: View {
    let store: StoreOf<ARFeature>

    var body: some View {
        Group {
            switch store.availability {
            case .checking:
                Color.black
            case .unsupported:
                PermissionNotice(
                    title: "AR Unavailable",
                    message: "This device doesn't support the augmented reality features Turbah needs. You can still use the compass.",
                    systemImage: "arkit",
                    showsSettingsButton: false
                )
            case .cameraDenied:
                PermissionNotice(
                    title: "Camera Access Needed",
                    message: "Turbah uses the camera to place a turbah on your floor, facing the Qibla.",
                    systemImage: "camera.fill"
                )
            case .ready:
                ARLiveView(store: store)
            }
        }
    }
}

private struct ARLiveView: View {
    let store: StoreOf<ARFeature>

    var body: some View {
        let guidance = ARGuidance(scene: store.scene, authorization: store.authorization)

        TurbahARView()
            .ignoresSafeArea()
            .overlay {
                ARHUD(
                    guidance: guidance,
                    site: store.site,
                    isCoachingActive: store.scene.isCoachingActive,
                    isPlaced: store.scene.phase == .placed
                ) {
                    store.send(.placeAgainTapped)
                }
            }
            .animation(.smooth, value: guidance)
            .animation(.smooth, value: store.scene.isCoachingActive)
            .animation(.smooth, value: store.scene.phase == .placed)
            .sensoryFeedback(.success, trigger: store.placementCount) { _, _ in
                store.hapticsEnabled
            }
    }
}
