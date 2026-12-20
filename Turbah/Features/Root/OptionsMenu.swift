import ComposableArchitecture
import SwiftUI

/// The gear menu at the top right, holding the app's few preferences. A menu rather than a
/// settings screen, since there are only a handful; options such as an app icon picker go here.
struct OptionsMenu: View {
    /// Whether to offer the compass-only "Show Details" toggle.
    let showsCompassOptions: Bool

    @Shared(.hapticsEnabled) private var hapticsEnabled
    @Shared(.showsCompassDetails) private var showsCompassDetails

    var body: some View {
        Menu("Options", systemImage: "gearshape") {
            if showsCompassOptions {
                Toggle("Show Details", systemImage: "info.circle", isOn: Binding($showsCompassDetails))
            }
            Toggle("Haptics", systemImage: "iphone.radiowaves.left.and.right", isOn: Binding($hapticsEnabled))
        }
    }
}
