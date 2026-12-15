import Foundation

/// A latitude/longitude pair in degrees (WGS 84).
nonisolated struct GeoCoordinate: Equatable, Hashable, Sendable {
    var latitude: Double
    var longitude: Double
}
