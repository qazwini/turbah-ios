import ComposableArchitecture
import SwiftUI

@main
struct TurbahApp: App {
    @State private var store = Store(initialState: RootFeature.State()) {
        RootFeature()
    } withDependencies: {
        #if DEBUG
        // Launch with `-TurbahDemoSensors YES` to drive the app with simulated location and
        // compass data (the simulator has no compass). Add `-TurbahDemoHeading 120` to pin it.
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "TurbahDemoSensors") {
            let fixedHeading = defaults.object(forKey: "TurbahDemoHeading") as? Double
                ?? (defaults.string(forKey: "TurbahDemoHeading")).flatMap(Double.init)
            $0.locationClient = .simulated(fixedHeading: fixedHeading)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            // Don't spin up sensors while the unit tests use the app as their host.
            if !isTesting {
                RootView(store: store)
            }
        }
    }
}
