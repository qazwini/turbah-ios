import ComposableArchitecture
import SwiftUI

/// The AR tab: the camera view with guidance overlaid.
struct ARContainerView: View {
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }
}

private struct ARLiveView: View {
    let store: StoreOf<ARFeature>

    var body: some View {
        let guidance = ARGuidance(scene: store.scene, authorization: store.authorization)

        TurbahARView()
            .ignoresSafeArea()
            .overlay {
                if let turnRight = guidance.edgeArrowPointsRight, !store.scene.isCoachingActive {
                    AREdgeIndicator(turnRight: turnRight)
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .overlay(alignment: .bottom) {
                if !store.scene.isCoachingActive {
                    HStack(alignment: .bottom, spacing: 12) {
                        ARStatusCard(guidance: guidance, site: store.site)
                        if store.scene.phase == .placed {
                            Button("Place Again", systemImage: "arrow.counterclockwise") {
                                store.send(.placeAgainTapped)
                            }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .controlSize(.large)
                            .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .padding()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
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
