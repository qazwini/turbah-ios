import ComposableArchitecture
import Foundation

/// Events produced by the location client.
nonisolated enum LocationEvent: Equatable, Sendable {
    case authorizationChanged(LocationAuthorization)
    case location(LocationReading)
    case heading(HeadingReading)
}

/// Location and compass access as a TCA dependency.
@DependencyClient
nonisolated struct LocationClient: Sendable {
    /// Whether this device has a magnetometer.
    var isHeadingAvailable: @Sendable () -> Bool = { false }
    /// Prompts for when-in-use authorization if it hasn't been determined yet.
    var requestAuthorization: @Sendable () async -> Void
    /// A stream of location, heading and authorization events. Location services start when the
    /// first stream is subscribed to and stop when the last one is cancelled.
    var events: @Sendable () async -> AsyncStream<LocationEvent> = { .finished }
}

extension LocationClient: DependencyKey {
    static var liveValue: LocationClient {
        LocationClient(
            isHeadingAvailable: { LocationManagerBridge.isHeadingAvailable },
            requestAuthorization: { await LocationManagerBridge.shared.requestAuthorization() },
            events: { await LocationManagerBridge.shared.subscribe() }
        )
    }

    static var previewValue: LocationClient { .simulated() }
    static let testValue = LocationClient()
}

nonisolated extension DependencyValues {
    var locationClient: LocationClient {
        get { self[LocationClient.self] }
        set { self[LocationClient.self] = newValue }
    }
}
