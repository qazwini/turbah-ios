import ComposableArchitecture
import Foundation

@Reducer
struct ARFeature {
    @ObservableState
    struct State: Equatable {
        enum Availability: Equatable {
            case checking
            case unsupported
            case cameraDenied
            case ready
        }

        @Shared(.selectedSite) var site
        @Shared(.turbahDistance) var turbahDistance
        @Shared(.hapticsEnabled) var hapticsEnabled

        var availability: Availability = .checking
        var authorization: LocationAuthorization = .notDetermined
        var location: LocationReading?
        var scene = ARSceneStatus()
        /// Whether the AR tab is visible and the app is in the foreground.
        var isActive = false
        /// Incremented each time the turbah is placed; drives haptics.
        var placementCount = 0

        var placementTarget: ARPlacementTarget? {
            guard let location else { return nil }
            return ARPlacementTarget(
                bearing: QiblaCalculator.bearing(from: location.coordinate, to: site.coordinate),
                distance: turbahDistance
            )
        }
    }

    enum Action: Equatable {
        case activeChanged(Bool)
        case cameraAccessResponse(Bool)
        case authorizationChanged(LocationAuthorization)
        case locationUpdated(LocationReading)
        case headingUpdated(HeadingReading)
        case placementSettingsChanged
        case placeAgainTapped
        case sceneEvent(ARSceneEvent)
    }

    nonisolated enum CancelID { case session }

    @Dependency(\.arSceneClient) var arScene

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case let .activeChanged(isActive):
                guard isActive != state.isActive else { return .none }
                state.isActive = isActive
                return isActive ? activate(&state) : deactivate()

            case let .cameraAccessResponse(granted):
                state.availability = granted ? .ready : .cameraDenied
                return granted && state.isActive ? startSession(state) : .none

            case let .authorizationChanged(authorization):
                state.authorization = authorization
                return .none

            case let .locationUpdated(reading):
                let previous = state.placementTarget
                state.location = reading
                return pushTargetIfNeeded(state, previous: previous)

            case let .headingUpdated(reading):
                guard state.isActive, state.availability == .ready else { return .none }
                return .run { _ in await arScene.updateHeading(reading) }

            case .placementSettingsChanged:
                guard state.availability == .ready else { return .none }
                return .run { [target = state.placementTarget] _ in await arScene.updateTarget(target) }

            case .placeAgainTapped:
                return .run { _ in await arScene.restart() }

            case let .sceneEvent(.status(status)):
                state.scene = status
                return .none

            case .sceneEvent(.placed):
                state.placementCount += 1
                return .none

            case .sceneEvent(.failed(.cameraDenied)):
                state.availability = .cameraDenied
                return .cancel(id: CancelID.session)

            case .sceneEvent(.failed(.other)):
                // ARKit recovers from most failures with a fresh session.
                return .run { _ in await arScene.restart() }
            }
        }
    }

    private func activate(_ state: inout State) -> Effect<Action> {
        guard arScene.isSupported() else {
            state.availability = .unsupported
            return .none
        }
        switch arScene.cameraAuthorization() {
        case .authorized:
            state.availability = .ready
            return startSession(state)
        case .denied:
            state.availability = .cameraDenied
            return .none
        case .notDetermined:
            return .run { send in
                await send(.cameraAccessResponse(await arScene.requestCameraAccess()))
            }
        }
    }

    private func deactivate() -> Effect<Action> {
        .merge(
            .cancel(id: CancelID.session),
            .run { _ in await arScene.pause() }
        )
    }

    private func startSession(_ state: State) -> Effect<Action> {
        .run { [target = state.placementTarget] send in
            await arScene.updateTarget(target)
            await arScene.start()
            for await event in await arScene.events() {
                await send(.sceneEvent(event))
            }
        }
        .cancellable(id: CancelID.session, cancelInFlight: true)
    }

    /// The bearing barely changes as the user moves, so only push meaningful changes.
    private func pushTargetIfNeeded(_ state: State, previous: ARPlacementTarget?) -> Effect<Action> {
        guard state.availability == .ready, let target = state.placementTarget else { return .none }
        if let previous, abs(AngleMath.signedDifference(from: previous.bearing, to: target.bearing)) < 0.2 {
            return .none
        }
        return .run { _ in await arScene.updateTarget(target) }
    }
}
