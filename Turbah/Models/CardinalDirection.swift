import Foundation

/// The 8-wind compass rose, used to label bearings ("293° NW").
nonisolated enum CardinalDirection: Int, CaseIterable, Sendable {
    case north, northEast, east, southEast, south, southWest, west, northWest

    init(bearing: Double) {
        let index = Int((AngleMath.normalized(bearing) + 22.5) / 45) % 8
        self = Self(rawValue: index) ?? .north
    }

    var abbreviation: LocalizedStringResource {
        switch self {
        case .north:     "N"
        case .northEast: "NE"
        case .east:      "E"
        case .southEast: "SE"
        case .south:     "S"
        case .southWest: "SW"
        case .west:      "W"
        case .northWest: "NW"
        }
    }
}
