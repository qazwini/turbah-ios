import SwiftUI

/// The Metal field behind the compass. See `compassField` in `CompassShaders.metal`.
///
/// Not animated itself: `CompassStage` interpolates the heading and passes it in, so the field
/// and the dial always render the same value.
struct CompassBackground: View {
    let heading: Double
    let proximity: Double
    let targetBearing: Double?
    /// Centre of the dial in this view's coordinate space.
    let dialCenter: CGPoint
    let dialRadius: CGFloat
    let time: TimeInterval
    /// Seconds since the user became aligned, or a negative value for no ripple.
    let rippleAge: TimeInterval
    let rippleStyle: RippleStyle

    var body: some View {
        Rectangle()
            .fill(
                ShaderLibrary.compassField(
                    .float2(dialCenter),
                    .float(dialRadius),
                    .float(Angle.degrees(heading).radians),
                    .float(Angle.degrees(targetBearing ?? 0).radians),
                    .float(targetBearing == nil ? 0 : 1),
                    .float(proximity),
                    .float(time),
                    .float(rippleAge),
                    .float(Float(rippleStyle.rawValue))
                )
            )
            .accessibilityHidden(true)
    }
}
