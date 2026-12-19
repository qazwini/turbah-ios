import ComposableArchitecture
import Foundation
import Testing
@testable import Turbah

private let dearborn = LocationReading(
    coordinate: GeoCoordinate(latitude: 42.3223, longitude: -83.1763),
    horizontalAccuracy: 10
)

private func heading(_ degrees: Double, accuracy: Double = 10) -> HeadingReading {
    HeadingReading(trueHeading: degrees, magneticHeading: degrees + 7, accuracy: accuracy, timestamp: Date(timeIntervalSince1970: 0))
}

@MainActor
@Suite("Compass feature")
struct CompassFeatureTests {
    @Test func aligningRecordsTheMomentForTheRipple() async throws {
        let now = Date(timeIntervalSince1970: 1_000)
        let store = TestStore(initialState: CompassFeature.State()) {
            CompassFeature()
        } withDependencies: {
            $0.date.now = now
        }
        store.exhaustivity = .off

        await store.send(.locationUpdated(dearborn))
        let qibla = try #require(store.state.targetBearing)

        await store.send(.headingUpdated(heading(qibla + 90)))
        #expect(!store.state.isAligned)
        #expect(store.state.turnOffset! < 0, "qibla is to the left")

        await store.send(.headingUpdated(heading(qibla + 1)))
        #expect(store.state.isAligned)
        #expect(store.state.alignedAt == now)
    }

    @Test func fallsBackToMagneticNorthWithoutTrueHeading() async {
        let store = TestStore(initialState: CompassFeature.State()) { CompassFeature() }
        store.exhaustivity = .off
        await store.send(.headingUpdated(HeadingReading(trueHeading: nil, magneticHeading: 42, accuracy: 10, timestamp: .distantPast)))
        #expect(store.state.isUsingMagneticNorth)
        #expect(store.state.heading == 42)
    }

    @Test func easesHeadingOnlyAfterTheFirstCompassReading() async {
        let store = TestStore(initialState: CompassFeature.State()) { CompassFeature() }
        store.exhaustivity = .off
        await store.send(.headingUpdated(heading(120)))
        #expect(!store.state.animatesHeadingChanges, "the dial starts where the phone points")
        await store.send(.headingUpdated(heading(130)))
        #expect(store.state.animatesHeadingChanges)
        var gyro = heading(131)
        gyro.isGyroStabilized = true
        await store.send(.headingUpdated(gyro))
        #expect(!store.state.animatesHeadingChanges, "gyro readings are already smooth")
    }

    @Test func flagsPoorCompassAccuracy() async {
        let store = TestStore(initialState: CompassFeature.State()) { CompassFeature() }
        store.exhaustivity = .off
        await store.send(.headingUpdated(heading(10, accuracy: 50)))
        #expect(store.state.isCompassAccuracyLow)
        await store.send(.headingUpdated(heading(10, accuracy: 8)))
        #expect(!store.state.isCompassAccuracyLow)
    }

    @Test func changingSiteResetsAlignment() async throws {
        let store = TestStore(initialState: CompassFeature.State()) {
            CompassFeature()
        } withDependencies: {
            $0.date.now = Date(timeIntervalSince1970: 0)
        }
        store.exhaustivity = .off
        await store.send(.locationUpdated(dearborn))
        let qibla = try #require(store.state.targetBearing)
        await store.send(.headingUpdated(heading(qibla)))
        #expect(store.state.isAligned)

        store.state.$site.withLock { $0 = .imamRidha }
        await store.send(.siteChanged)
        #expect(!store.state.isAligned)
        #expect(store.state.alignedAt == nil)
    }
}

@MainActor
@Suite("Root feature")
struct RootFeatureTests {
    @Test func routesHeadingOnlyToTheVisibleTab() async {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off

        await store.send(.locationEvent(.heading(heading(90))))
        await store.receive(\.compass.headingUpdated)

        await store.send(.tabSelected(.ar))
        await store.send(.locationEvent(.heading(heading(91))))
        await store.receive(\.ar.headingUpdated)
    }

    @Test func selectingASitePersistsAndNotifiesChildren() async {
        let store = TestStore(initialState: RootFeature.State()) { RootFeature() }
        store.exhaustivity = .off
        await store.send(.siteSelected(.imamHussain))
        await store.receive(\.compass.siteChanged)
        await store.receive(\.ar.placementSettingsChanged)
        #expect(store.state.site == .imamHussain)
        #expect(store.state.compass.site == .imamHussain)
        #expect(store.state.ar.site == .imamHussain)
    }
}

@MainActor
@Suite("AR feature")
struct ARFeatureTests {
    @Test func reportsUnsupportedDevices() async {
        let store = TestStore(initialState: ARFeature.State()) {
            ARFeature()
        } withDependencies: {
            $0.arSceneClient.isSupported = { false }
        }
        await store.send(.activeChanged(true)) {
            $0.isActive = true
            $0.availability = .unsupported
        }
    }

    @Test func reportsDeniedCamera() async {
        let store = TestStore(initialState: ARFeature.State()) {
            ARFeature()
        } withDependencies: {
            $0.arSceneClient.isSupported = { true }
            $0.arSceneClient.cameraAuthorization = { .denied }
        }
        await store.send(.activeChanged(true)) {
            $0.isActive = true
            $0.availability = .cameraDenied
        }
    }

    @Test func startsSessionAndForwardsTargetThenPausesWhenHidden() async {
        let targets = LockIsolated<[ARPlacementTarget?]>([])
        let started = LockIsolated(false)
        let paused = LockIsolated(false)
        let (events, continuation) = AsyncStream.makeStream(of: ARSceneEvent.self)

        var state = ARFeature.State()
        state.location = dearborn
        let store = TestStore(initialState: state) {
            ARFeature()
        } withDependencies: {
            $0.arSceneClient.isSupported = { true }
            $0.arSceneClient.cameraAuthorization = { .authorized }
            $0.arSceneClient.updateTarget = { target in targets.withValue { $0.append(target) } }
            $0.arSceneClient.start = { started.setValue(true) }
            $0.arSceneClient.pause = { paused.setValue(true) }
            $0.arSceneClient.events = { events }
        }

        await store.send(.activeChanged(true)) {
            $0.isActive = true
            $0.availability = .ready
        }
        continuation.yield(.placed)
        await store.receive(\.sceneEvent.placed) {
            $0.placementCount = 1
        }
        #expect(started.value)
        #expect(targets.value.count == 1)
        #expect(targets.value.first??.distance == TurbahDistance.default)

        await store.send(.activeChanged(false)) {
            $0.isActive = false
        }
        #expect(paused.value)
        continuation.finish()
    }
}
