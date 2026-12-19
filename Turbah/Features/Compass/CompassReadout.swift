import SwiftUI

/// The text in the middle of the dial: how far to turn, or confirmation that the user is facing
/// the target.
struct CompassReadout: View {
    let site: SacredSite
    let turnOffset: Double?
    let isAligned: Bool

    var body: some View {
        Group {
            if isAligned {
                AlignedReadout(site: site)
                    .transition(.blurReplace)
            } else if let turnOffset {
                TurnReadout(offset: turnOffset)
                    .transition(.blurReplace)
            } else {
                LocatingReadout()
                    .transition(.blurReplace)
            }
        }
        .animation(.smooth(duration: 0.4), value: isAligned)
        .animation(.smooth(duration: 0.4), value: turnOffset == nil)
        .multilineTextAlignment(.center)
    }
}

private struct TurnReadout: View {
    let offset: Double

    private var degrees: Int { Int(abs(offset).rounded()) }

    var body: some View {
        VStack(spacing: 2) {
            Text("\(degrees)°")
                .font(.system(.largeTitle, design: .rounded).monospacedDigit())
                .bold()
                .contentTransition(.numericText(value: Double(degrees)))
                .foregroundStyle(.white)
            Label(
                offset > 0 ? "Turn right" : "Turn left",
                systemImage: offset > 0 ? "arrow.turn.up.right" : "arrow.turn.up.left"
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(offset > 0 ? "Turn right \(degrees) degrees" : "Turn left \(degrees) degrees")
    }
}

private struct AlignedReadout: View {
    let site: SacredSite
    @ScaledMetric(relativeTo: .title3) private var glyphSize = 30

    var body: some View {
        VStack(spacing: 6) {
            SiteGlyph(site: site)
                .fill(.qiblaAccent, style: FillStyle(eoFill: true))
                .frame(width: glyphSize, height: glyphSize)
                .accessibilityHidden(true)
            Text("Facing the \(Text(site.directionTitle))")
                .font(.title3)
                .bold()
                .foregroundStyle(.qiblaAccent)
                .lineLimit(3)
                // At the largest text sizes, shrink rather than spill out of the ring.
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LocatingReadout: View {
    var body: some View {
        VStack(spacing: 8) {
            // Not a ProgressView: UIKit-backed views can't be drawn through the dial's ripple
            // distortion effect.
            Image(systemName: "location.fill")
                .font(.title2)
                .foregroundStyle(.qiblaAccent)
                .symbolEffect(.pulse, options: .repeating)
                .accessibilityHidden(true)
            Text("Finding your location")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}
