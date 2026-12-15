import Foundation
import Testing
@testable import Turbah

@Suite("Angle math")
struct AngleMathTests {
    @Test(arguments: [
        (0.0, 0.0), (360.0, 0.0), (-10.0, 350.0), (725.0, 5.0), (-725.0, 355.0),
    ])
    func normalizes(input: Double, expected: Double) {
        #expect(abs(AngleMath.normalized(input) - expected) < 1e-9)
    }

    @Test func signedDifferenceTakesTheShortWayAcrossNorth() {
        #expect(AngleMath.signedDifference(from: 355, to: 5) == 10)
        #expect(AngleMath.signedDifference(from: 5, to: 355) == -10)
        #expect(AngleMath.signedDifference(from: 90, to: 270) == 180)
        #expect(AngleMath.signedDifference(from: 370, to: 20) == 10)
    }
}

@Suite("Qibla calculator")
struct QiblaCalculatorTests {
    private let kaaba = SacredSite.kaaba.coordinate

    /// Reference bearings from published Qibla tables (great-circle, true north).
    @Test(arguments: [
        ("New York", 40.7128, -74.0060, 58.48),
        ("London", 51.5074, -0.1278, 118.99),
        ("Jakarta", -6.2088, 106.8456, 295.15),
        ("Sydney", -33.8688, 151.2093, 277.50),
        ("Cape Town", -33.9249, 18.4241, 23.0),
    ])
    func bearingMatchesReferenceTables(city: String, latitude: Double, longitude: Double, expected: Double) {
        let bearing = QiblaCalculator.bearing(
            from: GeoCoordinate(latitude: latitude, longitude: longitude),
            to: kaaba
        )
        #expect(abs(AngleMath.signedDifference(from: expected, to: bearing)) < 0.5, "\(city): \(bearing)")
    }

    @Test func bearingIsDueSouthFromDirectlyNorth() {
        let north = GeoCoordinate(latitude: 40, longitude: kaaba.longitude)
        #expect(abs(QiblaCalculator.bearing(from: north, to: kaaba) - 180) < 1e-6)
    }

    @Test func distanceFromNewYork() {
        let newYork = GeoCoordinate(latitude: 40.7128, longitude: -74.0060)
        let kilometers = QiblaCalculator.distance(from: newYork, to: kaaba) / 1000
        #expect(abs(kilometers - 10_300) < 50)
    }

    @Test func distanceToSelfIsZero() {
        #expect(QiblaCalculator.distance(from: kaaba, to: kaaba) < 1e-6)
    }
}

@Suite("Heading smoother")
struct HeadingSmootherTests {
    @Test func firstReadingIsTakenAsIs() {
        var smoother = HeadingSmoother()
        #expect(smoother.update(with: 725) == 5)
    }

    @Test func unwrapsAcrossNorthInsteadOfJumping() {
        var smoother = HeadingSmoother()
        smoother.update(with: 350)
        for _ in 0..<60 { smoother.update(with: 10) }
        let value = try! #require(smoother.value)
        #expect(abs(value - 370) < 0.01)
    }

    @Test func dampsSmallJitter() {
        var smoother = HeadingSmoother()
        smoother.update(with: 100)
        let next = smoother.update(with: 102)
        #expect(next > 100 && next < 101)
    }

    @Test func followsLargeTurnsImmediately() {
        var smoother = HeadingSmoother()
        smoother.update(with: 100)
        #expect(smoother.update(with: 160) == 160)
    }
}

@Suite("Alignment detector")
struct AlignmentDetectorTests {
    @Test func entersInsideEnterThresholdAndReportsTransitionOnce() {
        var detector = AlignmentDetector()
        #expect(detector.update(offset: 10) == false)
        #expect(detector.update(offset: 2.5) == true)
        #expect(detector.isAligned)
        #expect(detector.update(offset: 1) == false)
    }

    @Test func hysteresisKeepsAlignmentUntilExitThreshold() {
        var detector = AlignmentDetector()
        detector.update(offset: 0)
        detector.update(offset: -6)
        #expect(detector.isAligned)
        detector.update(offset: -7.5)
        #expect(!detector.isAligned)
        detector.update(offset: 5)
        #expect(!detector.isAligned, "must come back within the enter threshold")
    }
}

@Suite("Cardinal direction")
struct CardinalDirectionTests {
    @Test(arguments: [
        (0.0, CardinalDirection.north), (22.4, .north), (22.6, .northEast), (90, .east),
        (180, .south), (293, .northWest), (337.4, .northWest), (337.6, .north), (-45, .northWest),
    ])
    func mapsBearings(bearing: Double, expected: CardinalDirection) {
        #expect(CardinalDirection(bearing: bearing) == expected)
    }
}
