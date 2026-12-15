import ComposableArchitecture
import SwiftUI

/// The Qibla compass screen.
struct CompassView: View {
    let store: StoreOf<CompassFeature>
    /// Whether this tab is on screen; pauses the per-frame shader animation when it isn't.
    let isActive: Bool

    var body: some View {
        Group {
            switch store.authorization {
            case .denied, .restricted:
                PermissionNotice(
                    title: "Location Access Needed",
                    message: "Turbah uses your location to work out the direction of the Qibla. Your location never leaves your device.",
                    systemImage: "location.slash.fill"
                )
            case .notDetermined, .authorized:
                if store.isHeadingAvailable {
                    CompassScene(store: store, isActive: isActive)
                } else {
                    PermissionNotice(
                        title: "Compass Unavailable",
                        message: "This device doesn't have a compass.",
                        systemImage: "location.north.circle",
                        showsSettingsButton: false
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .onAppear { store.send(.onAppear) }
    }
}

/// The live compass: shader background, dial, readout and (optionally) details.
private struct CompassScene: View {
    let store: StoreOf<CompassFeature>
    let isActive: Bool

    /// Side of the square the background field is drawn in: twice the screen's diagonal, so it
    /// covers the screen wherever the dial sits.
    @State private var fieldSize: CGFloat = 2000
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let heading = store.heading ?? 0
        let turnOffset = store.turnOffset

        TimelineView(.animation(paused: !isActive)) { context in
            VStack {
                Spacer(minLength: 0)

                CompassStage(
                    heading: heading,
                    proximity: Self.proximity(for: turnOffset),
                    targetBearing: store.targetBearing,
                    isAligned: store.isAligned,
                    readout: CompassReadout(
                        site: store.site,
                        turnOffset: turnOffset,
                        isAligned: store.isAligned
                    ),
                    time: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600),
                    rippleAge: rippleAge(at: context.date),
                    rippleStyle: store.rippleStyle,
                    fieldSize: fieldSize
                )
                // TEMPORARY: tap the dial to replay the ripple while comparing styles.
                .overlay {
                    Button("Replay Ripple") {
                        store.send(.replayRippleTapped)
                    }
                    .buttonStyle(ReplayRippleButtonStyle())
                }
                .containerRelativeFrame([.horizontal, .vertical]) { length, axis in
                    axis == .horizontal ? length * 0.88 : length * 0.56
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 0)

                if store.showsDetails {
                    CompassDetails(
                        site: store.site,
                        targetBearing: store.targetBearing,
                        heading: store.heading,
                        distance: store.targetDistance
                    )
                    .padding(.horizontal)
                    .padding(.bottom)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            let size = proxy.size
            return 2 * (size.width * size.width + size.height * size.height).squareRoot()
        } action: { size in
            fieldSize = size
        }
        .animation(.smooth(duration: 0.2), value: heading)
        .animation(.smooth(duration: 0.5), value: store.targetBearing)
        .animation(.smooth, value: store.showsDetails)
        .overlay(alignment: .top) {
            if store.isCompassAccuracyLow {
                StatusBanner(
                    title: "Compass needs calibration",
                    message: "Move your iPhone in a figure 8, away from metal and magnets.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .padding(.horizontal)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.smooth, value: store.isCompassAccuracyLow)
        .sensoryFeedback(.success, trigger: store.isAligned) { wasAligned, isAligned in
            store.hapticsEnabled && !wasAligned && isAligned
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: Self.detent(for: turnOffset)) { _, _ in
            store.hapticsEnabled && !store.isAligned
        }
    }

    private func rippleAge(at date: Date) -> TimeInterval {
        guard !reduceMotion, let alignedAt = store.alignedAt else { return -1 }
        return date.timeIntervalSince(alignedAt)
    }

    /// 0 when facing away, rising to 1 when facing the target.
    private static func proximity(for offset: Double?) -> Double {
        guard let offset else { return 0 }
        return max(0, 1 - abs(offset) / 50)
    }

    /// Changes every 10° within 60° of the target, giving the compass a gentle "detent" feel.
    private static func detent(for offset: Double?) -> Int? {
        guard let offset, abs(offset) < 60 else { return nil }
        return Int((offset / 10).rounded(.towardZero))
    }
}

/// An invisible, full-size hit area over the dial.
private struct ReplayRippleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Circle()
            .fill(.clear)
            .contentShape(.circle)
    }
}

#Preview {
    CompassView(
        store: Store(initialState: CompassFeature.State(authorization: .authorized)) {
            CompassFeature()
        },
        isActive: true
    )
}
