import CoreMotion
import Testing
@testable import Turbah

/// `LocationManagerBridge.heading(from:)` in the `xTrueNorthZVertical` frame (x north, y west,
/// z up). Each matrix's rows are the device's x, y and z axes expressed in that frame.
struct MotionHeadingTests {
    private func matrix(x: SIMD3<Double>, y: SIMD3<Double>, z: SIMD3<Double>) -> CMRotationMatrix {
        CMRotationMatrix(m11: x.x, m12: x.y, m13: x.z, m21: y.x, m22: y.y, m23: y.z, m31: z.x, m32: z.y, m33: z.z)
    }

    private let north = SIMD3<Double>(1, 0, 0)
    private let west = SIMD3<Double>(0, 1, 0)
    private let up = SIMD3<Double>(0, 0, 1)

    @Test func flatWithTopTowardNorth() throws {
        let heading = try #require(LocationManagerBridge.heading(from: matrix(x: -west, y: north, z: up)))
        #expect(abs(heading) < 1e-9 || abs(heading - 360) < 1e-9)
    }

    @Test func flatWithTopTowardEast() throws {
        // Top points east (−west); the right edge then points south.
        let heading = try #require(LocationManagerBridge.heading(from: matrix(x: -north, y: -west, z: up)))
        #expect(abs(heading - 90) < 1e-9)
    }

    @Test func uprightWithCameraTowardWest() throws {
        // Held upright facing west: the back camera (−z) points west, so z points east.
        let heading = try #require(LocationManagerBridge.heading(from: matrix(x: north, y: up, z: -west)))
        #expect(abs(heading - 270) < 1e-9)
    }

    @Test func tiltedHalfwayKeepsTheSameHeading() throws {
        // Tilted 45° up from flat, facing south: top and camera both lean south.
        let s = 0.5.squareRoot()
        let south = -north
        let heading = try #require(LocationManagerBridge.heading(from: matrix(
            x: west, y: south * s + up * s, z: up * s - south * s
        )))
        #expect(abs(heading - 180) < 1e-9)
    }

    @Test func flatInLandscapeMeasuresAlongTheRightEdge() throws {
        // iPad flat in landscape with its right edge up the screen, pointing north; the device's
        // top edge then points west.
        let heading = try #require(LocationManagerBridge.heading(
            from: matrix(x: north, y: west, z: up), edgeUp: .right
        ))
        #expect(abs(heading) < 1e-9 || abs(heading - 360) < 1e-9)
    }

    @Test func flatInOtherLandscapeMeasuresAlongTheLeftEdge() throws {
        // Left edge up the screen and pointing east (−west); the device's top edge points south.
        let heading = try #require(LocationManagerBridge.heading(
            from: matrix(x: west, y: -north, z: up), edgeUp: .left
        ))
        #expect(abs(heading - 90) < 1e-9)
    }

    @Test func flatUpsideDownMeasuresAlongTheBottomEdge() throws {
        // Bottom edge up the screen and pointing south; the device's top edge points north.
        let heading = try #require(LocationManagerBridge.heading(
            from: matrix(x: -west, y: north, z: up), edgeUp: .bottom
        ))
        #expect(abs(heading - 180) < 1e-9)
    }

    @Test func uprightInLandscapeFollowsTheCamera() throws {
        // Held upright in landscape facing west: right edge up, back camera (−z) toward west.
        let heading = try #require(LocationManagerBridge.heading(
            from: matrix(x: up, y: -north, z: -west), edgeUp: .right
        ))
        #expect(abs(heading - 270) < 1e-9)
    }
}
