import RealityKit
import SwiftUI

/// Hosts the shared `ARView`. All session logic lives in `ARSceneController`; this view only
/// puts its view on screen.
struct TurbahARView: UIViewRepresentable {
    func makeUIView(context: Context) -> ARView {
        ARSceneController.shared.arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}
