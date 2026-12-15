import SwiftUI

/// Toolbar menu for choosing which site to face.
struct SitePicker: View {
    let selection: SacredSite
    let onSelect: @MainActor @Sendable (SacredSite) -> Void

    var body: some View {
        Menu {
            Picker("Face", selection: Binding(get: { selection }, set: { onSelect($0) })) {
                Label {
                    Text(SacredSite.kaaba.name)
                    Text("Qibla")
                } icon: {
                    KaabaGlyph()
                }
                .tag(SacredSite.kaaba)

                Section("Ziyarah") {
                    ForEach(SacredSite.ziyarahSites) { site in
                        Text(site.name)
                            .tag(site)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(selection.name)
                    .bold()
                Image(systemName: "chevron.down")
                    .font(.caption)
                    .bold()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
        }
        .accessibilityLabel(Text("Facing \(Text(selection.name))"))
    }
}
