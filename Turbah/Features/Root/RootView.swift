import ComposableArchitecture
import SwiftUI

struct RootView: View {
    @Bindable var store: StoreOf<RootFeature>
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $store.selectedTab.sending(\.tabSelected)) {
            Tab("Qibla", systemImage: "location.north.circle.fill", value: RootFeature.State.Tab.compass) {
                NavigationStack {
                    CompassView(
                        store: store.scope(state: \.compass, action: \.compass),
                        isActive: store.selectedTab == .compass && store.isSceneActive
                    )
                    .toolbar { RootToolbar(store: store, showsCompassOptions: true) }
                }
            }

            Tab("Turbah", systemImage: "arkit", value: RootFeature.State.Tab.ar) {
                NavigationStack {
                    ARContainerView(store: store.scope(state: \.ar, action: \.ar))
                        .toolbar { RootToolbar(store: store, showsCompassOptions: false) }
                }
            }
        }
        .tint(.qiblaAccent)
        .background { InterfaceOrientationReader() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            store.send(.scenePhaseChanged(isActive: phase == .active))
        }
    }
}

/// Toolbar shared by both tabs: the destination picker and the options menu.
private struct RootToolbar: ToolbarContent {
    let store: StoreOf<RootFeature>
    let showsCompassOptions: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SitePicker(selection: store.site) { site in
                store.send(.siteSelected(site), animation: .smooth)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            OptionsMenu(showsCompassOptions: showsCompassOptions)
        }
    }
}

#Preview {
    RootView(store: Store(initialState: RootFeature.State()) { RootFeature() })
}
