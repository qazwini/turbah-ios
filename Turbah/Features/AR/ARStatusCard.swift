import SwiftUI

/// The glass card at the bottom of the AR screen telling the user what's happening.
struct ARStatusCard: View {
    let guidance: ARGuidance
    let site: SacredSite

    var body: some View {
        HStack(spacing: 14) {
            ARStatusIcon(guidance: guidance, site: site)
                .font(.title2)
                .frame(minWidth: 32)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(isSuccess ? AnyShapeStyle(.qiblaAccent) : AnyShapeStyle(.primary))
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
        .contentTransition(.opacity)
    }

    private var isSuccess: Bool {
        guidance == .placedInView
    }

    private var title: LocalizedStringResource {
        switch guidance {
        case .interrupted: "Camera paused"
        case .needsLocationPermission: "Location access needed"
        case .findingLocation: "Finding your location"
        case .movingTooFast: "Slow down"
        case .lowDetail: "More light needed"
        case .initializing: "Getting ready"
        case .calibrateCompass: "Compass needs calibration"
        case .findFloor: "Find the floor"
        case .faceTarget: "Face the \(site.directionTitle)"
        case .calibrating: "Hold still"
        case .placedOffScreen: "Your turbah is placed"
        case .placedInView: "Facing the \(site.directionTitle)"
        }
    }

    private var message: LocalizedStringResource {
        switch guidance {
        case .interrupted: "The camera will resume when it's available."
        case .needsLocationPermission: "Turn on location in Settings to find the Qibla."
        case .findingLocation: "This only takes a moment."
        case .movingTooFast: "Move your iPhone more slowly."
        case .lowDetail: "Point at a textured floor in good light."
        case .initializing: "Hold your iPhone up and move it slowly."
        case .calibrateCompass: "Move your iPhone in a figure 8, away from metal and magnets."
        case .findFloor: "Point your iPhone at the floor and move it slowly."
        case let .faceTarget(degrees):
            degrees > 0 ? "Turn right \(abs(degrees))°." : "Turn left \(abs(degrees))°."
        case .calibrating: "Keep facing this way while Turbah lines up your turbah."
        case let .placedOffScreen(turnRight): turnRight ? "Turn right to see it." : "Turn left to see it."
        case .placedInView: "Your turbah is placed in front of you."
        }
    }
}

private struct ARStatusIcon: View {
    let guidance: ARGuidance
    let site: SacredSite
    @ScaledMetric(relativeTo: .title2) private var glyphSize = 26

    var body: some View {
        switch guidance {
        case let .calibrating(progress):
            ProgressView(value: progress)
                .progressViewStyle(.circular)
                .tint(.qiblaAccent)
        case .findingLocation, .initializing:
            ProgressView()
        case .placedInView:
            SiteGlyph(site: site)
                .fill(.qiblaAccent, style: FillStyle(eoFill: true))
                .frame(width: glyphSize, height: glyphSize)
                .transition(.scale.combined(with: .opacity))
        default:
            Image(systemName: symbolName)
                .foregroundStyle(symbolStyle)
                .symbolEffect(.pulse, options: .repeating, isActive: isAttention)
        }
    }

    private var isAttention: Bool {
        switch guidance {
        case .calibrateCompass, .movingTooFast, .lowDetail: true
        default: false
        }
    }

    private var symbolStyle: Color {
        isAttention ? .yellow : .white
    }

    private var symbolName: String {
        switch guidance {
        case .interrupted: "video.slash.fill"
        case .needsLocationPermission: "location.slash.fill"
        case .movingTooFast: "tortoise.fill"
        case .lowDetail: "lightbulb.max.fill"
        case .calibrateCompass: "exclamationmark.triangle.fill"
        case .findFloor: "square.dashed"
        case let .faceTarget(degrees): degrees > 0 ? "arrow.turn.up.right" : "arrow.turn.up.left"
        case let .placedOffScreen(turnRight): turnRight ? "arrow.turn.up.right" : "arrow.turn.up.left"
        case .findingLocation, .initializing, .calibrating, .placedInView: "circle"
        }
    }
}

#Preview {
    VStack {
        ARStatusCard(guidance: .calibrating(progress: 0.4), site: .kaaba)
        ARStatusCard(guidance: .placedInView, site: .kaaba)
        ARStatusCard(guidance: .placedOffScreen(turnRight: true), site: .imamHussain)
    }
    .padding()
    .background(.gray)
}
