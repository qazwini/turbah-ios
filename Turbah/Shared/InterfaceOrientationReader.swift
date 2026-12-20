import SwiftUI
import UIKit

/// Tells the location bridge which device edge is at the top of the screen, so the compass
/// heading follows the interface when an iPad rotates.
///
/// SwiftUI has no interface orientation, so this reads the window scene's geometry. It's sensor
/// work, not layout: the heading has to be measured along whichever edge is up.
struct InterfaceOrientationReader: UIViewRepresentable {
    func makeUIView(context: Context) -> ReaderView { ReaderView() }
    func updateUIView(_ uiView: ReaderView, context: Context) {}

    final class ReaderView: UIView {
        private var observation: NSKeyValueObservation?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            observation = window?.windowScene?.observe(\.effectiveGeometry, options: [.initial]) { scene, _ in
                MainActor.assumeIsolated {
                    LocationManagerBridge.shared.screenEdgeUp = Self.edgeUp(for: scene.effectiveGeometry.interfaceOrientation)
                }
            }
        }

        private static func edgeUp(for orientation: UIInterfaceOrientation) -> ScreenEdgeUp {
            switch orientation {
            case .portraitUpsideDown: .bottom
            // Home side on the right: the device turned a quarter counterclockwise, right edge up.
            case .landscapeRight: .right
            case .landscapeLeft: .left
            default: .top
            }
        }
    }
}
