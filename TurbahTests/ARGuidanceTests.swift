import Testing
@testable import Turbah

@Suite("AR guidance")
struct ARGuidanceTests {
    private func status(
        tracking: ARSceneStatus.Tracking = .normal,
        phase: ARSceneStatus.Phase,
        accuracyLow: Bool = false,
        interrupted: Bool = false,
        angle: Double? = nil
    ) -> ARSceneStatus {
        var status = ARSceneStatus()
        status.tracking = tracking
        status.phase = phase
        status.isCompassAccuracyLow = accuracyLow
        status.isInterrupted = interrupted
        status.relativeTargetAngle = angle
        return status
    }

    @Test func interruptionTakesPriority() {
        let guidance = ARGuidance(scene: status(tracking: .excessiveMotion, phase: .placed, interrupted: true), authorization: .denied)
        #expect(guidance == .interrupted)
    }

    @Test func deniedLocationBeatsTrackingProblems() {
        #expect(ARGuidance(scene: status(tracking: .excessiveMotion, phase: .waitingForLocation), authorization: .denied) == .needsLocationPermission)
    }

    @Test func limitedTrackingMapsToSpecificAdvice() {
        #expect(ARGuidance(scene: status(tracking: .excessiveMotion, phase: .findingFloor), authorization: .authorized) == .movingTooFast)
        #expect(ARGuidance(scene: status(tracking: .insufficientFeatures, phase: .findingFloor), authorization: .authorized) == .lowDetail)
        #expect(ARGuidance(scene: status(tracking: .relocalizing, phase: .placed), authorization: .authorized) == .initializing)
    }

    @Test func calibratingAsksForFigureEightWhenCompassIsPoor() {
        #expect(ARGuidance(scene: status(phase: .calibrating(progress: 0.3), accuracyLow: true), authorization: .authorized) == .calibrateCompass)
        #expect(ARGuidance(scene: status(phase: .calibrating(progress: 0.3)), authorization: .authorized) == .calibrating(progress: 0.3))
    }

    @Test func placedGuidanceDependsOnWhereTheTurbahIs() {
        #expect(ARGuidance(scene: status(phase: .placed, angle: 10), authorization: .authorized) == .placedInView)
        #expect(ARGuidance(scene: status(phase: .placed, angle: 95), authorization: .authorized) == .placedOffScreen(turnRight: true))
        #expect(ARGuidance(scene: status(phase: .placed, angle: -40), authorization: .authorized) == .placedOffScreen(turnRight: false))
        #expect(ARGuidance(scene: status(phase: .placed, angle: nil), authorization: .authorized) == .placedInView)
    }

    @Test func asksTheUserToFaceTheTargetBeforeCalibrating() {
        let right = ARGuidance(scene: status(phase: .facingTarget, angle: 42), authorization: .authorized)
        #expect(right == .faceTarget(degrees: 42))
        #expect(right.edgeArrowPointsRight == true)

        let left = ARGuidance(scene: status(phase: .facingTarget, angle: -90), authorization: .authorized)
        #expect(left.edgeArrowPointsRight == false)
    }

    @Test func facingTargetWithoutAnyCompassReadingAsksForCalibration() {
        #expect(ARGuidance(scene: status(phase: .facingTarget, angle: nil), authorization: .authorized) == .calibrateCompass)
    }

    @Test func noEdgeArrowWhileCalibratingOrInView() {
        #expect(ARGuidance.calibrating(progress: 0.5).edgeArrowPointsRight == nil)
        #expect(ARGuidance.placedInView.edgeArrowPointsRight == nil)
    }
}
