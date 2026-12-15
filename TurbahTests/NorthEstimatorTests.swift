import Foundation
import Testing
@testable import Turbah

@Suite("North estimator")
struct NorthEstimatorTests {
    /// Deterministic pseudo-random noise in [-1, 1].
    private func noise(_ index: Int) -> Double {
        sin(Double(index) * 12.9898) * 0.5 + sin(Double(index) * 4.1414) * 0.5
    }

    @Test func averagesNoisyCompassIntoAPreciseOffset() throws {
        var estimator = NorthEstimator()
        let trueOffset = 37.0
        for index in 0..<120 {
            let worldYaw = Double(index * 7 % 360)
            let compass = worldYaw + trueOffset + noise(index) * 10
            estimator.addSample(worldYaw: worldYaw, compassHeading: compass, headingAccuracy: 10)
        }
        let estimate = try #require(estimator.estimate)
        #expect(abs(AngleMath.signedDifference(from: trueOffset, to: estimate.offset)) < 1.5)
        #expect(estimator.isReliable)
    }

    @Test func handlesOffsetsThatStraddleNorth() throws {
        var estimator = NorthEstimator()
        for index in 0..<40 {
            let jitter = index.isMultiple(of: 2) ? 2.0 : -2.0
            estimator.addSample(worldYaw: 100, compassHeading: 100 + jitter, headingAccuracy: 5)
        }
        let estimate = try #require(estimator.estimate)
        // A naive arithmetic mean of 358 and 2 would give 180.
        #expect(abs(AngleMath.signedDifference(from: 0, to: estimate.offset)) < 0.01)
    }

    @Test func rejectsInvalidAndInaccurateReadings() {
        var estimator = NorthEstimator()
        let invalid = estimator.addSample(worldYaw: 0, compassHeading: 10, headingAccuracy: -1)
        let inaccurate = estimator.addSample(worldYaw: 0, compassHeading: 10, headingAccuracy: 60)
        #expect(!invalid)
        #expect(!inaccurate)
        #expect(estimator.estimate == nil)
    }

    @Test func isNotReliableWithTooFewSamples() {
        var estimator = NorthEstimator()
        for _ in 0..<(estimator.minimumSamples - 1) {
            estimator.addSample(worldYaw: 0, compassHeading: 10, headingAccuracy: 5)
        }
        #expect(!estimator.isReliable)
        #expect(estimator.progress < 1)
    }

    @Test func isNotReliableWhenSamplesDisagree() {
        var estimator = NorthEstimator()
        for index in 0..<60 {
            estimator.addSample(worldYaw: 0, compassHeading: Double(index * 37 % 360), headingAccuracy: 10)
        }
        #expect(!estimator.isReliable)
    }

    @Test func discardsOldestSamplesBeyondCapacity() {
        var estimator = NorthEstimator()
        estimator.capacity = 10
        for _ in 0..<10 { estimator.addSample(worldYaw: 0, compassHeading: 90, headingAccuracy: 5) }
        for _ in 0..<10 { estimator.addSample(worldYaw: 0, compassHeading: 20, headingAccuracy: 5) }
        #expect(estimator.samples.count == 10)
        #expect(abs(estimator.estimate!.offset - 20) < 1e-6)
    }

    @Test func convertsBearingToWorldYaw() throws {
        var estimator = NorthEstimator()
        estimator.addSample(worldYaw: 30, compassHeading: 100, headingAccuracy: 5) // offset 70
        let yaw = try #require(estimator.worldYaw(forBearing: 52))
        #expect(abs(yaw - 342) < 1e-6)
    }
}

@Suite("AR world geometry")
struct ARGeometryTests {
    @Test(arguments: [0.0, 45, 90, 179, 271, 359])
    func yawAndDirectionRoundTrip(yaw: Double) {
        let direction = ARSceneController.direction(forYaw: yaw)
        #expect(abs(AngleMath.signedDifference(from: yaw, to: ARSceneController.yaw(of: direction))) < 1e-3)
    }

    @Test func yawConventionMatchesCompass() {
        // −Z is yaw 0 ("north" when offset is 0), +X is 90° (clockwise seen from above).
        // Tolerances allow for single-precision trigonometry.
        #expect(abs(ARSceneController.yaw(of: SIMD3(0, 0, -1)) - 0) < 1e-3)
        #expect(abs(ARSceneController.yaw(of: SIMD3(1, 0, 0)) - 90) < 1e-3)
        #expect(abs(ARSceneController.yaw(of: SIMD3(0, 0, 1)) - 180) < 1e-3)
        #expect(abs(ARSceneController.yaw(of: SIMD3(-1, 0, 0)) - 270) < 1e-3)
    }
}
