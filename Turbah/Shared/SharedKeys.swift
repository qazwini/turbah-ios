import ComposableArchitecture
import Foundation

/// User preferences persisted in `UserDefaults`, shared across features via `@Shared`.
extension SharedKey where Self == AppStorageKey<SacredSite>.Default {
    /// The site the compass and AR views point toward.
    static var selectedSite: Self {
        Self[.appStorage("selectedSite"), default: .kaaba]
    }
}

extension SharedKey where Self == AppStorageKey<Bool>.Default {
    static var hapticsEnabled: Self {
        Self[.appStorage("hapticsEnabled"), default: true]
    }

    /// Whether the compass shows the bearing / heading / distance row under the dial.
    static var showsCompassDetails: Self {
        Self[.appStorage("showsCompassDetails"), default: false]
    }
}
