import SwiftUI

/// The dial and its shader background, rendered from a *single* animated heading.
///
/// Conforming to `Animatable` means SwiftUI interpolates `heading` and `proximity` once per frame
/// and calls `body` with the in-between values. Both the dial's rotation and the shader read
/// those same values, so they can never drift apart mid-turn (which happens if each is animated
/// separately: one as a Core Animation transform, the other as re-rendered shader arguments).
struct CompassStage: View, Animatable {
    /// Unwrapped heading in degrees.
    var heading: Double
    /// 0…1, how close the user is to facing the target.
    var proximity: Double

    let targetBearing: Double?
    let isAligned: Bool
    let readout: CompassReadout
    /// Seconds for ambient motion in the shader.
    let time: TimeInterval
    /// Seconds since alignment, or negative for no ripple.
    let rippleAge: TimeInterval
    let rippleStyle: RippleStyle
    /// Side of the square the shader field is drawn in.
    let fieldSize: CGFloat

    @State private var dialRadius: CGFloat = 150

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(heading, proximity) }
        set {
            heading = newValue.first
            proximity = newValue.second
        }
    }

    var body: some View {
        CompassDial(
            heading: heading,
            targetBearing: targetBearing,
            // Derived from the interpolated heading so the arc tracks the dial exactly.
            turnOffset: targetBearing.map { AngleMath.signedDifference(from: heading, to: $0) },
            isAligned: isAligned
        )
        .overlay { readout }
        .scaleEffect(rippleStyle.thumpsDial ? Self.thump(at: rippleAge) : 1)
        .layerEffect(
            ShaderLibrary.rippleLayer(
                .boundingRect,
                .float(rippleAge),
                .float(Float(rippleStyle.rawValue)),
                .float(dialRadius),
                // Full strength, so the dial moves exactly with the grid behind it.
                .float(1)
            ),
            maxSampleOffset: CGSize(width: 24, height: 24),
            // Kept on permanently (it's a pass-through when there's no ripple): toggling it on at
            // the moment of alignment renders one frame of garbage while SwiftUI sets up the
            // offscreen layer.
            isEnabled: rippleStyle != .none
        )
        .onGeometryChange(for: CGFloat.self) { proxy in
            min(proxy.size.width, proxy.size.height) / 2
        } action: { radius in
            dialRadius = radius
        }
        // The field is drawn as an oversized square centred on the dial, so the shader's centre
        // is the dial's centre by construction. It's clipped to the screen, so only visible
        // pixels are shaded.
        .background {
            CompassBackground(
                heading: heading,
                proximity: proximity,
                targetBearing: targetBearing,
                dialCenter: CGPoint(x: fieldSize / 2, y: fieldSize / 2),
                dialRadius: dialRadius,
                time: time,
                rippleAge: rippleAge,
                rippleStyle: rippleStyle
            )
            .frame(width: fieldSize, height: fieldSize)
            .allowsHitTesting(false)
        }
    }

    /// A small damped "thump" of the dial as the ripple leaves it.
    private static func thump(at age: TimeInterval) -> CGFloat {
        guard age >= 0, age < 1.5 else { return 1 }
        return 1 + 0.03 * exp(-age * 5) * sin(age * 16)
    }
}
