import ComposableArchitecture
import Foundation

/// The app's root: owns the tab selection, the single location/heading stream, and the
/// settings sheet, and forwards sensor data to the compass and AR features.
@Reducer
struct RootFeature {
    @ObservableState
    struct State: Equatable {
        enum Tab: Hashable {
            case compass
            case ar
        }

        var selectedTab: Tab = .compass
        var isSceneActive = false
        var isShowingSettings = false
        var compass = CompassFeature.State()
        var ar = ARFeature.State()

        @Shared(.selectedSite) var site
    }

    enum Action: Equatable {
        case scenePhaseChanged(isActive: Bool)
        case tabSelected(State.Tab)
        case siteSelected(SacredSite)
        case settingsPresented(Bool)
        case locationEvent(LocationEvent)
        case compass(CompassFeature.Action)
        case ar(ARFeature.Action)
    }

    nonisolated enum CancelID { case location }

    @Dependency(\.locationClient) var locationClient

    var body: some Reducer<State, Action> {
        Scope(state: \.compass, action: \.compass) { CompassFeature() }
        Scope(state: \.ar, action: \.ar) { ARFeature() }

        Reduce { state, action in
            switch action {
            case let .scenePhaseChanged(isActive):
                guard isActive != state.isSceneActive else { return .none }
                state.isSceneActive = isActive
                let streaming: Effect<Action> = isActive ? startLocationUpdates() : .cancel(id: CancelID.location)
                return .merge(streaming, updateARActivity(state))

            case let .tabSelected(tab):
                state.selectedTab = tab
                return updateARActivity(state)

            case let .siteSelected(site):
                state.$site.withLock { $0 = site }
                return .merge(
                    .send(.compass(.siteChanged)),
                    .send(.ar(.placementSettingsChanged))
                )

            case let .settingsPresented(isPresented):
                state.isShowingSettings = isPresented
                // The turbah distance may have changed.
                return isPresented ? .none : .send(.ar(.placementSettingsChanged))

            case let .locationEvent(.authorizationChanged(authorization)):
                return .merge(
                    .send(.compass(.authorizationChanged(authorization))),
                    .send(.ar(.authorizationChanged(authorization)))
                )

            case let .locationEvent(.location(reading)):
                return .merge(
                    .send(.compass(.locationUpdated(reading))),
                    .send(.ar(.locationUpdated(reading)))
                )

            case let .locationEvent(.heading(reading)):
                switch state.selectedTab {
                case .compass: return .send(.compass(.headingUpdated(reading)))
                case .ar: return .send(.ar(.headingUpdated(reading)))
                }

            case .compass, .ar:
                return .none
            }
        }
    }

    private func startLocationUpdates() -> Effect<Action> {
        .run { send in
            await locationClient.requestAuthorization()
            for await event in await locationClient.events() {
                await send(.locationEvent(event))
            }
        }
        .cancellable(id: CancelID.location, cancelInFlight: true)
    }

    private func updateARActivity(_ state: State) -> Effect<Action> {
        .send(.ar(.activeChanged(state.isSceneActive && state.selectedTab == .ar)))
    }
}
