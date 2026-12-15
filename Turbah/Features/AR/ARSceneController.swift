import ARKit
import RealityKit
import simd

/// Runs the AR session and places the turbah.
///
/// ## How placement works
/// 1. The session runs with `.gravity` alignment: "down" is exact, yaw is arbitrary.
/// 2. Once a floor is found, the user turns to face the target, guided by the compass.
/// 3. While they face it and hold steady, every frame pairs the camera's yaw in the AR world with
///    the latest compass heading and feeds it to a `NorthEstimator`. Averaging many of these pairs
///    locks true north into the AR world far more precisely than a single compass reading (or
///    ARKit's `.gravityAndHeading`, which samples the compass once).
/// 4. Once the estimate is reliable, the turbah is placed on the floor, `distance` meters in
///    front of the user along the bearing to the target.
/// 5. Sampling continues, and the turbah is nudged if the estimate improves.
///
/// There is a single shared instance because there is a single camera; `ARSceneClient` exposes
/// it to reducers and `TurbahARView` hosts its view.
@MainActor
final class ARSceneController: NSObject {
    static let shared = ARSceneController()

    private(set) lazy var arView: ARView = makeARView()

    private var subscribers: [UUID: AsyncStream<ARSceneEvent>.Continuation] = [:]
    private var status = ARSceneStatus()
    private var lastPublishTime: TimeInterval = 0

    private var estimator = NorthEstimator()
    private var latestHeading: HeadingReading?
    private var target: ARPlacementTarget?
    private var placement: Placement?
    private var hasHorizontalPlane = false

    private var isRunning = false
    private var needsReset = true
    private var pausedAt: Date?

    private var lastSampleTime: TimeInterval = 0
    private var lastCameraYaw: (yaw: Double, time: TimeInterval)?
    /// Smoothed camera rotation speed around the vertical axis, in degrees per second.
    private var yawRate: Double = 0
    private var reliableSince: TimeInterval?
    /// Whether the user is facing the target according to the compass (before placement).
    private var facing = AlignmentDetector(enterThreshold: Tuning.facingEnterThreshold, exitThreshold: Tuning.facingExitThreshold)
    /// When the compass started reporting poor accuracy, if it currently is.
    private var lowAccuracySince: TimeInterval?

    private let worldAnchor = AnchorEntity(world: matrix_identity_float4x4)
    private var turbah: Entity?
    private var halo: Entity?
    private var pathRoot = Entity()

    private struct Placement {
        /// The user's position on the floor when the turbah was placed.
        var origin: SIMD3<Float>
        /// World yaw (degrees) the turbah was placed along.
        var yaw: Double
        var distance: Double
        var position: SIMD3<Float>
    }

    /// Sampling and placement tuning.
    private enum Tuning {
        /// Seconds between north samples.
        static let sampleInterval: TimeInterval = 0.1
        /// Ignore compass readings older than this.
        static let maximumHeadingAge: TimeInterval = 0.5
        /// Don't sample while the user is turning faster than this (°/s); the compass lags.
        static let maximumYawRate: Double = 25
        /// Only sample when the camera's forward vector is at least this horizontal (cos of ~60°).
        static let minimumHorizontalComponent: Float = 0.5
        /// Re-place the turbah when the north estimate moves by more than this (°).
        static let refinementThreshold: Double = 1.5
        /// Pausing for longer than this resets tracking on resume.
        static let resumeWithoutResetWindow: TimeInterval = 30
        /// The user counts as facing the target within this many degrees (by compass)…
        static let facingEnterThreshold: Double = 15
        /// …and stops counting once they turn further than this.
        static let facingExitThreshold: Double = 25
        /// Only ask the user to calibrate after accuracy has been low for this long.
        static let lowAccuracyGracePeriod: TimeInterval = 3
    }

    // MARK: - Public API

    func subscribe() -> AsyncStream<ARSceneEvent> {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(
            of: ARSceneEvent.self,
            bufferingPolicy: .bufferingNewest(16)
        )
        continuation.yield(.status(status))
        continuation.onTermination = { _ in
            Task { @MainActor in ARSceneController.shared.subscribers[id] = nil }
        }
        subscribers[id] = continuation
        return stream
    }

    func start() {
        guard ARWorldTrackingConfiguration.isSupported, !isRunning else { return }
        if let pausedAt, Date.now.timeIntervalSince(pausedAt) > Tuning.resumeWithoutResetWindow {
            needsReset = true
        }

        let configuration = ARWorldTrackingConfiguration()
        configuration.worldAlignment = .gravity
        configuration.planeDetection = [.horizontal]
        configuration.environmentTexturing = .automatic

        var options: ARSession.RunOptions = []
        if needsReset {
            resetPlacementState()
            options = [.resetTracking, .removeExistingAnchors]
            needsReset = false
        }
        arView.session.run(configuration, options: options)
        isRunning = true
        pausedAt = nil
    }

    func pause() {
        guard isRunning else { return }
        arView.session.pause()
        isRunning = false
        pausedAt = .now
    }

    func restart() {
        if isRunning {
            arView.session.pause()
            isRunning = false
        }
        needsReset = true
        start()
    }

    func updateHeading(_ heading: HeadingReading) {
        latestHeading = heading
    }

    func updateTarget(_ target: ARPlacementTarget?) {
        self.target = target
    }

    // MARK: - Setup

    private func makeARView() -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.session.delegate = self
        view.scene.addAnchor(worldAnchor)
        worldAnchor.addChild(pathRoot)

        let coaching = ARCoachingOverlayView()
        coaching.session = view.session
        coaching.goal = .horizontalPlane
        coaching.activatesAutomatically = true
        coaching.delegate = self
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(coaching)
        return view
    }

    private func resetPlacementState() {
        estimator.reset()
        placement = nil
        hasHorizontalPlane = false
        reliableSince = nil
        facing.reset()
        lowAccuracySince = nil
        lastCameraYaw = nil
        yawRate = 0
        turbah?.removeFromParent()
        halo?.removeFromParent()
        pathRoot.children.removeAll()
        status.phase = target == nil ? .waitingForLocation : .findingFloor
        status.relativeTargetAngle = nil
    }

    // MARK: - Per-frame processing

    private func process(transform: simd_float4x4, trackingState: ARCamera.TrackingState, time: TimeInterval) {
        var next = status
        next.tracking = Self.tracking(from: trackingState)
        next.isCompassAccuracyLow = isCompassAccuracyPersistentlyLow(time: time)

        let compassOffset = compassTurnOffset()
        if let compassOffset {
            facing.update(offset: compassOffset)
        } else {
            facing.reset()
        }

        let cameraPosition = SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
        // The camera looks down its local −Z axis.
        let forward = -SIMD3(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z)
        let horizontalComponent = simd_length(SIMD2(forward.x, forward.z))
        let cameraYaw: Double? = horizontalComponent > 0.15 ? Self.yaw(of: forward) : nil

        updateYawRate(cameraYaw: cameraYaw, time: time)

        if next.tracking == .normal {
            // Before placement, only learn north while the user faces the target: that's the
            // pose we'll place in, and it keeps the user from waiting on calibration while
            // pointing elsewhere.
            if placement != nil || facing.isAligned {
                sampleNorth(cameraYaw: cameraYaw, horizontalComponent: horizontalComponent, time: time)
            }
            if !status.isCoachingActive {
                updatePlacement(cameraPosition: cameraPosition, time: time)
            }
        }

        next.phase = currentPhase()
        next.relativeTargetAngle = relativeTargetAngle(
            cameraPosition: cameraPosition,
            cameraYaw: cameraYaw,
            compassOffset: compassOffset
        )
        publish(next, time: time)
    }

    /// The signed turn (°) from the compass heading to the target, if both are known and fresh.
    private func compassTurnOffset() -> Double? {
        guard let target, let heading = latestHeading,
              Date.now.timeIntervalSince(heading.timestamp) <= Tuning.maximumHeadingAge,
              heading.accuracy >= 0
        else { return nil }
        return AngleMath.signedDifference(from: heading.bestHeading, to: target.bearing)
    }

    private func isCompassAccuracyPersistentlyLow(time: TimeInterval) -> Bool {
        guard let accuracy = latestHeading?.accuracy,
              accuracy < 0 || accuracy > HeadingReading.lowAccuracyThreshold
        else {
            lowAccuracySince = nil
            return false
        }
        if lowAccuracySince == nil { lowAccuracySince = time }
        return time - (lowAccuracySince ?? time) >= Tuning.lowAccuracyGracePeriod
    }

    private func updateYawRate(cameraYaw: Double?, time: TimeInterval) {
        defer { lastCameraYaw = cameraYaw.map { ($0, time) } }
        guard let cameraYaw, let last = lastCameraYaw, time > last.time else { return }
        let rate = abs(AngleMath.signedDifference(from: last.yaw, to: cameraYaw)) / (time - last.time)
        yawRate = yawRate * 0.7 + rate * 0.3
    }

    private func sampleNorth(cameraYaw: Double?, horizontalComponent: Float, time: TimeInterval) {
        guard time - lastSampleTime >= Tuning.sampleInterval,
              let cameraYaw,
              horizontalComponent >= Tuning.minimumHorizontalComponent,
              yawRate <= Tuning.maximumYawRate,
              let heading = latestHeading,
              Date.now.timeIntervalSince(heading.timestamp) <= Tuning.maximumHeadingAge,
              let trueHeading = heading.trueHeading
        else { return }

        lastSampleTime = time
        estimator.addSample(worldYaw: cameraYaw, compassHeading: trueHeading, headingAccuracy: heading.accuracy)
    }

    private func updatePlacement(cameraPosition: SIMD3<Float>, time: TimeInterval) {
        guard let target, estimator.isReliable,
              let targetYaw = estimator.worldYaw(forBearing: target.bearing)
        else { return }
        if reliableSince == nil { reliableSince = time }

        if let placement {
            let drift = abs(AngleMath.signedDifference(from: placement.yaw, to: targetYaw))
            if drift > Tuning.refinementThreshold || abs(placement.distance - target.distance) > 0.005 {
                place(origin: placement.origin, yaw: targetYaw, distance: target.distance, isInitial: false)
            }
            return
        }

        let spot = cameraPosition + Self.direction(forYaw: targetYaw) * Float(target.distance)
        // If no surface clearly looks like the floor, accept the lowest one after a short wait.
        let waitedLongEnough = time - (reliableSince ?? time) > 4
        guard let floorHeight = floorHeight(below: spot, cameraHeight: cameraPosition.y, acceptAnySurface: waitedLongEnough)
        else { return }

        let origin = SIMD3(cameraPosition.x, floorHeight, cameraPosition.z)
        place(origin: origin, yaw: targetYaw, distance: target.distance, isInitial: true)
    }

    /// Finds the height of the floor below a point by raycasting straight down against detected
    /// horizontal planes (treated as infinite, so the floor needn't be scanned at that exact spot).
    private func floorHeight(below point: SIMD3<Float>, cameraHeight: Float, acceptAnySurface: Bool) -> Float? {
        let query = ARRaycastQuery(
            origin: SIMD3(point.x, cameraHeight, point.z),
            direction: SIMD3(0, -1, 0),
            allowing: .existingPlaneInfinite,
            alignment: .horizontal
        )
        let hits = arView.session.raycast(query)
            .filter { $0.worldTransform.columns.3.y < cameraHeight - 0.2 }

        if let floor = hits.first(where: { ($0.anchor as? ARPlaneAnchor)?.classification == .floor }) {
            return floor.worldTransform.columns.3.y
        }
        guard let lowest = hits.map(\.worldTransform.columns.3.y).min() else { return nil }
        // A surface ~0.9 m or more below a hand-held phone is almost certainly the floor rather
        // than a table.
        return acceptAnySurface || cameraHeight - lowest > 0.9 ? lowest : nil
    }

    private func place(origin: SIMD3<Float>, yaw: Double, distance: Double, isInitial: Bool) {
        let direction = Self.direction(forYaw: yaw)
        let position = origin + direction * Float(distance)
        // Rotating by θ about +Y turns −Z toward −X; our yaw turns −Z toward +X, hence the sign.
        let orientation = simd_quatf(angle: -Float(AngleMath.radians(yaw)), axis: [0, 1, 0])
        placement = Placement(origin: origin, yaw: yaw, distance: distance, position: position)

        let turbah = turbah ?? TurbahEntityFactory.makeTurbah()
        let halo = halo ?? TurbahEntityFactory.makeHalo()
        self.turbah = turbah
        self.halo = halo
        let finalTransform = Transform(scale: .one, rotation: orientation, translation: position)

        if isInitial || turbah.parent == nil {
            worldAnchor.addChild(halo)
            worldAnchor.addChild(turbah)
            halo.transform = finalTransform
            // Drop in from just above the floor.
            var start = finalTransform
            start.translation.y += 0.25
            start.scale = SIMD3(repeating: 0.6)
            turbah.transform = start
            turbah.move(to: finalTransform, relativeTo: worldAnchor, duration: 0.7, timingFunction: .easeOut)
            rebuildPath(from: origin, to: position, direction: direction, animated: true)
            broadcast(.placed)
        } else {
            turbah.move(to: finalTransform, relativeTo: worldAnchor, duration: 0.5, timingFunction: .easeInOut)
            halo.move(to: finalTransform, relativeTo: worldAnchor, duration: 0.5, timingFunction: .easeInOut)
            rebuildPath(from: origin, to: position, direction: direction, animated: false)
        }
    }

    /// Lays a trail of glowing dots on the floor from in front of the user up to the turbah.
    private func rebuildPath(from origin: SIMD3<Float>, to end: SIMD3<Float>, direction: SIMD3<Float>, animated: Bool) {
        pathRoot.children.removeAll()
        let start: Float = 0.25
        let stop = simd_distance(SIMD2(origin.x, origin.z), SIMD2(end.x, end.z)) - 0.12
        guard stop > start else { return }

        let spacing: Float = 0.1
        let count = Int((stop - start) / spacing) + 1
        for index in 0..<count {
            let along = start + Float(index) * spacing
            // Fade in toward the turbah.
            let opacity = 0.25 + 0.55 * Float(index + 1) / Float(count)
            let dot = TurbahEntityFactory.makePathDot(opacity: opacity)
            let transform = Transform(translation: origin + direction * along + SIMD3(0, 0.001, 0))
            pathRoot.addChild(dot)
            if animated {
                var hidden = transform
                hidden.scale = SIMD3(repeating: 0.001)
                dot.transform = hidden
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350 + 45 * index))
                    dot.move(to: transform, relativeTo: pathRoot, duration: 0.35, timingFunction: .easeOut)
                }
            } else {
                dot.transform = transform
            }
        }
    }

    private func currentPhase() -> ARSceneStatus.Phase {
        if target == nil { return .waitingForLocation }
        if placement != nil { return .placed }
        if !hasHorizontalPlane { return .findingFloor }
        if !facing.isAligned { return .facingTarget }
        return .calibrating(progress: estimator.progress)
    }

    private func relativeTargetAngle(cameraPosition: SIMD3<Float>, cameraYaw: Double?, compassOffset: Double?) -> Double? {
        // Before placement the compass is the best guide.
        guard let placement else { return compassOffset?.rounded() }
        guard let cameraYaw else { return nil }
        let toTurbah = placement.position - cameraPosition
        guard simd_length(SIMD2(toTurbah.x, toTurbah.z)) > 0.05 else { return nil }
        return AngleMath.signedDifference(from: cameraYaw, to: Self.yaw(of: toTurbah)).rounded()
    }

    // MARK: - Publishing

    private func publish(_ next: ARSceneStatus, time: TimeInterval) {
        guard next != status else { return }
        // Only the guidance angle changes every frame; throttle those updates to ~12 Hz.
        var withoutAngle = next
        withoutAngle.relativeTargetAngle = status.relativeTargetAngle
        if withoutAngle == status, time - lastPublishTime < 1.0 / 12 { return }

        status = next
        lastPublishTime = time
        broadcast(.status(next))
    }

    private func publishImmediately() {
        broadcast(.status(status))
    }

    private func broadcast(_ event: ARSceneEvent) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    // MARK: - Geometry

    /// Yaw of a vector in degrees, clockwise from the world's −Z axis toward +X.
    nonisolated static func yaw(of vector: SIMD3<Float>) -> Double {
        AngleMath.normalized(AngleMath.degrees(Double(atan2(vector.x, -vector.z))))
    }

    /// Unit horizontal vector for a yaw in degrees (inverse of `yaw(of:)`).
    nonisolated static func direction(forYaw yaw: Double) -> SIMD3<Float> {
        let radians = Float(AngleMath.radians(yaw))
        return SIMD3(sin(radians), 0, -cos(radians))
    }

    private static func tracking(from state: ARCamera.TrackingState) -> ARSceneStatus.Tracking {
        switch state {
        case .notAvailable: .notAvailable
        case .normal: .normal
        case .limited(.initializing): .initializing
        case .limited(.relocalizing): .relocalizing
        case .limited(.excessiveMotion): .excessiveMotion
        case .limited(.insufficientFeatures): .insufficientFeatures
        case .limited: .initializing
        }
    }
}

// MARK: - ARSessionDelegate

// ARKit calls the delegate on the main queue because `delegateQueue` is left as `nil`.
extension ARSceneController: @preconcurrency ARSessionDelegate {
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        // Copy out the values we need; holding on to ARFrames starves ARKit's frame pool.
        process(transform: frame.camera.transform, trackingState: frame.camera.trackingState, time: frame.timestamp)
    }

    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        if anchors.contains(where: { ($0 as? ARPlaneAnchor)?.alignment == .horizontal }) {
            hasHorizontalPlane = true
        }
    }

    func session(_ session: ARSession, didFailWithError error: any Error) {
        isRunning = false
        needsReset = true
        if let arError = error as? ARError, arError.code == .cameraUnauthorized {
            broadcast(.failed(.cameraDenied))
        } else {
            broadcast(.failed(.other(error.localizedDescription)))
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        status.isInterrupted = true
        publishImmediately()
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        status.isInterrupted = false
        // The world may have shifted while the camera was off; start clean.
        restart()
        publishImmediately()
    }
}

// MARK: - ARCoachingOverlayViewDelegate

extension ARSceneController: @preconcurrency ARCoachingOverlayViewDelegate {
    func coachingOverlayViewWillActivate(_ coachingOverlayView: ARCoachingOverlayView) {
        status.isCoachingActive = true
        publishImmediately()
    }

    func coachingOverlayViewDidDeactivate(_ coachingOverlayView: ARCoachingOverlayView) {
        status.isCoachingActive = false
        publishImmediately()
    }

    func coachingOverlayViewDidRequestSessionReset(_ coachingOverlayView: ARCoachingOverlayView) {
        restart()
    }
}
