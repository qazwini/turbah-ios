import SwiftUI

/// The row of figures under the dial: target bearing, current heading and distance.
struct CompassDetails: View {
    let site: SacredSite
    let targetBearing: Double?
    /// Unwrapped heading; normalized here for display.
    let heading: Double?
    let distance: Double?

    var body: some View {
        HStack(alignment: .top) {
            DetailColumn(title: site.directionTitle) {
                BearingText(bearing: targetBearing)
            }
            DetailColumn(title: "Heading") {
                BearingText(bearing: heading.map(AngleMath.normalized))
            }
            DetailColumn(title: "Distance") {
                if let distance {
                    Text(
                        Measurement(value: distance, unit: UnitLength.meters),
                        format: .measurement(width: .abbreviated, usage: .road, numberFormatStyle: .number.precision(.fractionLength(0)))
                    )
                } else {
                    Text(verbatim: "—")
                }
            }
        }
    }
}

private struct DetailColumn<Value: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let value: Value

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            value
                .font(.title3.monospacedDigit())
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// "293° NW"
private struct BearingText: View {
    let bearing: Double?

    var body: some View {
        if let bearing {
            let rounded = Int(bearing.rounded()) % 360
            Text("\(rounded)° \(Text(CardinalDirection(bearing: bearing).abbreviation))")
        } else {
            Text(verbatim: "—")
        }
    }
}
