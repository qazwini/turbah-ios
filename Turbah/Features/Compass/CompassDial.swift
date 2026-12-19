import SwiftUI

/// The compass dial: a rotating ring of ticks, a fixed lubber line showing where the phone
/// points, an arc showing how far to turn, and the target marker on the rim.
///
/// All parts are sized as fractions of the dial's radius so it scales to any screen.
struct CompassDial: View {
    /// Smoothed, unwrapped heading in degrees.
    let heading: Double
    /// Bearing to the target in degrees, if known.
    let targetBearing: Double?
    /// Shortest signed turn to the target, in degrees.
    let turnOffset: Double?
    let isAligned: Bool
    /// The site being faced; picks the target marker's glyph.
    let site: SacredSite

    @State private var radius: CGFloat = 150

    var body: some View {
        ZStack {
            DialTicks()
                .rotationEffect(.degrees(-heading))

            if let turnOffset, !isAligned {
                TurnArc(offset: turnOffset, radius: radius)
                    .transition(.opacity)
            }

            LubberLine(isAligned: isAligned, radius: radius)

            if let targetBearing {
                TargetMarker(site: site, isAligned: isAligned, radius: radius)
                    // Unwrapped on purpose: `targetBearing - heading` stays continuous as the
                    // heading moves, so the marker never animates the long way around.
                    .rotationEffect(.degrees(targetBearing - heading))
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onGeometryChange(for: CGFloat.self) { proxy in
            min(proxy.size.width, proxy.size.height) / 2
        } action: { newRadius in
            radius = newRadius
        }
        .animation(.smooth(duration: 0.35), value: isAligned)
    }
}

/// Proportions of the dial, as fractions of its radius.
enum DialMetrics {
    static let ringOuter: CGFloat = 0.84
    static let labelRadius: CGFloat = 0.64
    static let innerRing: CGFloat = 0.52
    static let arcRadius: CGFloat = 0.8
}

// MARK: - Ticks

/// The rotating ring: a tick every 2°, a stronger tick every 10°, numerals every 30°, and
/// cardinal letters. Drawn in a single `Canvas` pass for performance.
private struct DialTicks: View {
    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let ringOuter = radius * DialMetrics.ringOuter
            context.translateBy(x: size.width / 2, y: size.height / 2)

            for degree in stride(from: 0, to: 360, by: 2) {
                let isMajor = degree.isMultiple(of: 10)
                let isCardinal = degree.isMultiple(of: 90)
                let length = radius * (isCardinal ? 0.09 : isMajor ? 0.065 : 0.035)
                let opacity = isCardinal ? 1 : isMajor ? 0.6 : 0.26
                let width: CGFloat = isCardinal ? 2 : 1

                var tick = Path()
                tick.move(to: CGPoint(x: 0, y: -ringOuter))
                tick.addLine(to: CGPoint(x: 0, y: -ringOuter + length))

                var tickContext = context
                tickContext.rotate(by: .degrees(Double(degree)))
                tickContext.stroke(
                    tick,
                    with: .color(.white.opacity(opacity)),
                    style: StrokeStyle(lineWidth: width, lineCap: .round)
                )
            }

            let labelRadius = radius * DialMetrics.labelRadius
            for degree in stride(from: 0, to: 360, by: 30) {
                let label: Text
                if degree.isMultiple(of: 90) {
                    label = Text(CardinalDirection(bearing: Double(degree)).abbreviation)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                } else {
                    label = Text(degree, format: .number)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.45))
                }
                var labelContext = context
                labelContext.rotate(by: .degrees(Double(degree)))
                labelContext.draw(
                    context.resolve(label),
                    at: CGPoint(x: 0, y: -labelRadius),
                    anchor: .center
                )
            }

            let innerRadius = radius * DialMetrics.innerRing
            let inner = Path(ellipseIn: CGRect(
                x: -innerRadius, y: -innerRadius,
                width: innerRadius * 2, height: innerRadius * 2
            ))
            context.stroke(inner, with: .color(.white.opacity(0.07)), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Turn arc

/// A translucent gold arc from the lubber line to the target, like the bearing arc in Compass.
private struct TurnArc: View {
    let offset: Double
    let radius: CGFloat

    var body: some View {
        let arcRadius = radius * DialMetrics.arcRadius
        Circle()
            .trim(from: 0, to: min(abs(offset), 359.9) / 360)
            .stroke(.qiblaAccent.opacity(0.32), style: StrokeStyle(lineWidth: radius * 0.06, lineCap: .butt))
            .frame(width: arcRadius * 2, height: arcRadius * 2)
            .rotationEffect(.degrees(-90))
            // Mirror for counter-clockwise turns so the arc always starts at 12 o'clock.
            .scaleEffect(x: offset < 0 ? -1 : 1, y: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Lubber line

/// The fixed marker at 12 o'clock showing the direction the phone is pointing.
private struct LubberLine: View {
    let isAligned: Bool
    let radius: CGFloat

    var body: some View {
        Capsule()
            .fill(isAligned ? AnyShapeStyle(.qiblaAccent) : AnyShapeStyle(.white))
            .frame(width: 3, height: radius * 0.14)
            .shadow(color: .qiblaAccent.opacity(isAligned ? 0.9 : 0), radius: 8)
            // Span the tick ring, from its outer edge inward.
            .offset(y: -radius * (DialMetrics.ringOuter - 0.05))
            .accessibilityHidden(true)
    }
}

// MARK: - Target marker

/// The site's marker (the Ka'ba or a shrine) that sits outside the rim of the dial at the
/// target's bearing.
private struct TargetMarker: View {
    let site: SacredSite
    let isAligned: Bool
    let radius: CGFloat

    var body: some View {
        let size = radius * 0.13
        SiteGlyph(site: site)
            .fill(.qiblaAccent, style: FillStyle(eoFill: true))
            .frame(width: size, height: size)
            .shadow(color: .qiblaAccent.opacity(isAligned ? 0.9 : 0.35), radius: isAligned ? 14 : 6)
            .scaleEffect(isAligned ? 1.2 : 1)
            .offset(y: -radius + size / 2)
            .accessibilityHidden(true)
    }
}

#Preview {
    CompassDial(heading: 280, targetBearing: 52, turnOffset: 132, isAligned: false, site: .kaaba)
        .padding()
        .background(.black)
}
