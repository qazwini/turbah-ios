import Foundation

/// Helpers for working with compass angles expressed in degrees.
///
/// Compass math is full of wrap-around bugs (359° → 0°). Every place in the app that
/// compares or subtracts angles goes through these helpers.
nonisolated enum AngleMath {
    /// Wraps any angle into `[0, 360)`.
    static func normalized(_ degrees: Double) -> Double {
        let wrapped = degrees.truncatingRemainder(dividingBy: 360)
        return wrapped < 0 ? wrapped + 360 : wrapped
    }

    /// The shortest signed rotation that takes `from` to `to`, in `(-180, 180]`.
    ///
    /// Positive values are clockwise (turn right), negative values are counter-clockwise (turn left).
    static func signedDifference(from: Double, to: Double) -> Double {
        let difference = normalized(to - from)
        return difference > 180 ? difference - 360 : difference
    }

    static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
    static func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
}
