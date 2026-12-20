#if DEBUG
import RealityKit
import SwiftUI

/// The turbah, its glow and the path to it, rendered with a fixed camera over a transparent
/// background, as they'd appear on the floor about a metre ahead of a phone held at chest height.
struct ARStagedScene: UIViewRepresentable {
    let stage: ARScreenshotStage

    /// The phone's height above the floor and how far down it's tilted. Match these to how the
    /// floor photo was taken so the turbah sits on it convincingly.
    private static let cameraHeight: Float = 1.3
    private static let cameraPitchDegrees: Float = 62.8
    private static let verticalFieldOfView: Float = 62
    /// How far ahead the turbah sits; the same distance the app places it at.
    private static let turbahDistance: Float = 0.9

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(.clear)
        view.isOpaque = false
        view.backgroundColor = .clear

        let anchor = AnchorEntity(world: .zero)
        view.scene.addAnchor(anchor)

        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = Self.verticalFieldOfView
        camera.position = [0, Self.cameraHeight, 0]
        camera.orientation = simd_quatf(angle: -Self.cameraPitchDegrees * .pi / 180, axis: [1, 0, 0])
        anchor.addChild(camera)

        let light = DirectionalLight()
        light.light.intensity = 3000
        light.look(at: .zero, from: [0.6, 2, 0.8], relativeTo: nil)
        anchor.addChild(light)

        if stage == .placed {
            let position = SIMD3<Float>(0, 0, -Self.turbahDistance)
            let halo = TurbahEntityFactory.makeHalo()
            halo.position = position
            anchor.addChild(halo)
            let turbah = TurbahEntityFactory.makeTurbah()
            turbah.position = position
            anchor.addChild(turbah)

            // The same dotted path the app lays from the user's feet to the turbah.
            let start: Float = 0.25
            let stop = Self.turbahDistance - 0.12
            let count = Int((stop - start) / 0.1) + 1
            for index in 0..<count {
                let dot = TurbahEntityFactory.makePathDot(opacity: 0.25 + 0.55 * Float(index + 1) / Float(count))
                dot.position = [0, 0.001, -(start + Float(index) * 0.1)]
                anchor.addChild(dot)
            }
        }
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}
#endif
