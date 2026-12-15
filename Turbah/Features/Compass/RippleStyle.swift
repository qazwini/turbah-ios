import ComposableArchitecture
import Foundation

/// The alignment ripple's look.
///
/// TEMPORARY: exists so the styles can be compared on device. Once one is chosen, hard-code it,
/// then delete this type, the Settings picker, the dial's tap-to-replay, and the unused styles
/// in `RippleStyles.h`.
nonisolated enum RippleStyle: Int, CaseIterable, Identifiable, Sendable {
    // Raw values must match `ripple::Style` in RippleStyles.h.
    case none = 0
    case original = 1
    case drop = 2
    case apple = 3
    case pond = 4
    case shockwave = 5
    case halo = 6
    case sonar = 7

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .none: "None"
        case .original: "Original"
        case .drop: "Drop"
        case .apple: "Apple (WWDC24)"
        case .pond: "Pond"
        case .shockwave: "Shockwave"
        case .halo: "Halo"
        case .sonar: "Sonar"
        }
    }

    var summary: String {
        switch self {
        case .none: "No ripple."
        case .original: "The first version: one travelling sine band."
        case .drop: "Three dispersive rings with a sheen and a prismatic edge."
        case .apple: "Apple's WWDC24 ripple, default parameters."
        case .pond: "Apple's model, slower and gentler, lingering across the screen."
        case .shockwave: "One sharp, lens-like ring with a prismatic edge."
        case .halo: "A soft band of light sweeps outward and lights the grid. No distortion."
        case .sonar: "Three crisp, evenly spaced pings."
        }
    }

    /// How long the effect runs, in seconds.
    var duration: TimeInterval {
        switch self {
        case .none: 0
        case .pond: 5
        default: 4
        }
    }

    /// Whether the dial gives a small "thump" as the ripple leaves it.
    var thumpsDial: Bool { self == .drop }
}

extension SharedKey where Self == AppStorageKey<RippleStyle>.Default {
    static var rippleStyle: Self {
        Self[.appStorage("rippleStyle"), default: .apple]
    }
}
