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
    let site: SacredSite
    let readout: CompassReadout
    /// Seconds for ambient motion in the shader.
    let time: TimeInterval
    /// Seconds since alignment, or negative for no ripple.
    let rippleAge: TimeInterval
    let rippleStyle: RippleStyle
    /// The area the shader field should cover, in global coordinates (the whole screen).
    let canvas: CGRect

    /// The stage's own frame in global coordinates; its centre is the dial's centre.
    @State private var stageFrame: CGRect = .zero

    private var dialRadius: CGFloat {
        min(stageFrame.width, stageFrame.height) / 2
    }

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
            isAligned: isAligned,
            site: site
        )
        .overlay {
            // Keep the readout inside the dial's inner ring, so long site names wrap instead of
            // running over the tick marks.
            readout
                .frame(maxWidth: dialRadius * 2 * DialMetrics.innerRing * 0.92)
        }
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
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            stageFrame = frame
        }
        // The field is drawn exactly the size of the screen and shifted from the stage onto it,
        // with the dial's centre passed in. Shading costs per pixel, so this matters: the old
        // oversized square (twice the screen's diagonal) shaded about seven times as many pixels
        // as the screen has, every frame.
        //
        // If the stage is mid-animation and `stageFrame` already holds its final value, the
        // field's edges are off by the difference for a moment, but the dial's centre is still
        // exact (the offset and the centre move by the same amount), and the edges are black.
        .background {
            CompassBackground(
                heading: heading,
                proximity: proximity,
                targetBearing: targetBearing,
                dialCenter: CGPoint(x: stageFrame.midX - canvas.minX, y: stageFrame.midY - canvas.minY),
                dialRadius: dialRadius,
                time: time,
                rippleAge: rippleAge,
                rippleStyle: rippleStyle
            )
            .frame(width: canvas.width, height: canvas.height)
            .offset(x: canvas.midX - stageFrame.midX, y: canvas.midY - stageFrame.midY)
            .allowsHitTesting(false)
        }
    }

    /// A small damped "thump" of the dial as the ripple leaves it.
    private static func thump(at age: TimeInterval) -> CGFloat {
        guard age >= 0, age < 1.5 else { return 1 }
        return 1 + 0.03 * exp(-age * 5) * sin(age * 16)
    }
}
