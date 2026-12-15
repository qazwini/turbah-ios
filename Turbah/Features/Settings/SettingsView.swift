import ComposableArchitecture
import SwiftUI

/// App preferences. Every setting is `@Shared` app storage, so there's no reducer: features
/// that care read the same shared keys.
struct SettingsView: View {
    @Shared(.turbahDistance) private var turbahDistance
    @Shared(.hapticsEnabled) private var hapticsEnabled
    @Shared(.showsCompassDetails) private var showsCompassDetails
    @Shared(.rippleStyle) private var rippleStyle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                // TEMPORARY: for comparing ripple styles on device.
                Section {
                    Picker("Ripple Style", selection: Binding($rippleStyle)) {
                        ForEach(RippleStyle.allCases) { style in
                            Text(verbatim: style.name).tag(style)
                        }
                    }
                } header: {
                    Text(verbatim: "Testing")
                } footer: {
                    Text(verbatim: "\(rippleStyle.summary) Tap the compass dial to replay the ripple.")
                }

                Section {
                    Toggle("Show Details", isOn: Binding($showsCompassDetails))
                } header: {
                    Text("Compass")
                } footer: {
                    Text("Shows the Qibla bearing, your heading and the distance below the compass.")
                }

                Section {
                    VStack(alignment: .leading) {
                        LabeledContent("Distance in front of you") {
                            Text(
                                Measurement(value: turbahDistance, unit: UnitLength.meters),
                                format: .measurement(width: .abbreviated, usage: .person, numberFormatStyle: .number.precision(.fractionLength(0...1)))
                            )
                            .monospacedDigit()
                            .contentTransition(.numericText(value: turbahDistance))
                        }
                        Slider(
                            value: Binding($turbahDistance),
                            in: TurbahDistance.range,
                            step: TurbahDistance.step
                        ) {
                            Text("Distance in front of you")
                        } minimumValueLabel: {
                            Image(systemName: "figure.stand")
                                .accessibilityLabel("Closer")
                        } maximumValueLabel: {
                            Image(systemName: "figure.walk")
                                .accessibilityLabel("Farther")
                        }
                    }
                } header: {
                    Text("AR Turbah")
                } footer: {
                    Text("Where the turbah is placed, measured from your iPhone. Changes apply right away.")
                }

                Section {
                    Toggle("Haptics", isOn: Binding($hapticsEnabled))
                } footer: {
                    Text("A gentle tap as you turn, and a confirmation when you face the Qibla.")
                }

                Section("Accuracy Tips") {
                    TipRow(
                        systemImage: "iphone.gen3.radiowaves.left.and.right",
                        title: "Keep away from metal",
                        message: "Magnets, laptops, cars and steel furniture bend the compass. Phone cases with magnets do too."
                    )
                    TipRow(
                        systemImage: "infinity",
                        title: "Calibrate if asked",
                        message: "When Turbah asks, move your iPhone in a figure 8 a few times."
                    )
                    TipRow(
                        systemImage: "location.fill",
                        title: "True north",
                        message: "Turbah uses your location to correct for magnetic declination, so the Qibla is measured from true north."
                    )
                }

                Section {
                    LabeledContent("Version", value: Bundle.main.versionString)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark", role: .confirm) {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct TipRow: View {
    let systemImage: String
    let title: LocalizedStringResource
    let message: LocalizedStringResource

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(.qiblaAccent)
        }
    }
}

private extension Bundle {
    var versionString: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
}
