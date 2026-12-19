import ComposableArchitecture
import Foundation

@Reducer
struct CompassFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.selectedSite) var site
        @Shared(.hapticsEnabled) var hapticsEnabled
        @Shared(.showsCompassDetails) var showsDetails
        @Shared(.rippleStyle) var rippleStyle

        var authorization: LocationAuthorization = .notDetermined
        var isHeadingAvailable = true
        var location: LocationReading?
        var headingAccuracy: Double?
        /// `true` when true north is unavailable and we're falling back to magnetic north.
        var isUsingMagneticNorth = false
        /// Whether the dial should ease to the latest heading. Not for the first reading (the
        /// dial would swing round from north on launch) nor for gyro-fused readings, which arrive
        /// every frame already smooth (see `HeadingReading.isGyroStabilized`).
        var animatesHeadingChanges = false
        /// When the user most recently became aligned; drives the ripple animation.
        var alignedAt: Date?

        var smoother = HeadingSmoother()
        var alignment = AlignmentDetector()

        /// Smoothed, *unwrapped* device heading in degrees (may exceed 360 or go negative).
        var heading: Double? { smoother.value }

        /// Bearing from the user to the selected site, in degrees from true north.
        var targetBearing: Double? {
            location.map { QiblaCalculator.bearing(from: $0.coordinate, to: site.coordinate) }
        }

        /// Distance to the selected site in meters.
        var targetDistance: Double? {
            location.map { QiblaCalculator.distance(from: $0.coordinate, to: site.coordinate) }
        }

        /// How far the user needs to turn, in degrees. Positive = turn right.
        var turnOffset: Double? {
            guard let heading, let targetBearing else { return nil }
            return AngleMath.signedDifference(from: heading, to: targetBearing)
        }

        var isAligned: Bool { alignment.isAligned }

        var isCompassAccuracyLow: Bool {
            guard let headingAccuracy else { return false }
            return headingAccuracy < 0 || headingAccuracy > HeadingReading.lowAccuracyThreshold
        }
    }

    enum Action: Equatable {
        case onAppear
        case authorizationChanged(LocationAuthorization)
        case locationUpdated(LocationReading)
        case headingUpdated(HeadingReading)
        case siteChanged
        /// TEMPORARY: replays the ripple so styles can be compared without re-aligning.
        case replayRippleTapped
    }

    @Dependency(\.date) var date
    @Dependency(\.locationClient) var locationClient

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                state.isHeadingAvailable = locationClient.isHeadingAvailable()
                return .none

            case let .authorizationChanged(authorization):
                state.authorization = authorization
                return .none

            case let .locationUpdated(reading):
                state.location = reading
                updateAlignment(&state)
                return .none

            case let .headingUpdated(reading):
                state.animatesHeadingChanges = state.heading != nil && !reading.isGyroStabilized
                state.smoother.update(with: reading.bestHeading, smooths: !reading.isGyroStabilized)
                state.headingAccuracy = reading.accuracy
                state.isUsingMagneticNorth = reading.trueHeading == nil
                updateAlignment(&state)
                return .none

            case .replayRippleTapped:
                state.alignedAt = date.now
                return .none

            case .siteChanged:
                state.alignment.reset()
                state.alignedAt = nil
                updateAlignment(&state)
                return .none
            }
        }
    }

    private func updateAlignment(_ state: inout State) {
        guard let offset = state.turnOffset else {
            state.alignment.reset()
            return
        }
        if state.alignment.update(offset: offset) {
            state.alignedAt = date.now
        }
    }
}
