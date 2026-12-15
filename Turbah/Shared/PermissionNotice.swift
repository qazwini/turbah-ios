import SwiftUI

/// Full-screen explanation shown when a permission the feature depends on is unavailable,
/// with a button to jump to the app's page in Settings.
struct PermissionNotice: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let systemImage: String
    /// Whether the user can fix this in Settings (false for e.g. unsupported hardware).
    var showsSettingsButton = true

    @Environment(\.openURL) private var openURL

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
            }
        } description: {
            Text(message)
        } actions: {
            if showsSettingsButton {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(.qiblaAccent)
            }
        }
    }
}

#Preview {
    PermissionNotice(
        title: "Location Access Needed",
        message: "Turbah uses your location to work out the direction of the Qibla.",
        systemImage: "location.slash.fill"
    )
}
