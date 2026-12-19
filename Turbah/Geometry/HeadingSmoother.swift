import Foundation

/// Smooths a noisy compass heading and *unwraps* it into a continuous angle.
///
/// The output is not confined to `[0, 360)`: turning clockwise past north goes 359 → 360 → 361
/// rather than jumping back to 0. Views can animate this value directly without spinning the
/// long way around.
///
/// Smoothing is adaptive: small deltas (sensor jitter) are heavily damped, while large deltas
/// (the user actually turning) are followed quickly so the compass never feels laggy.
nonisolated struct HeadingSmoother: Equatable, Sendable {
    /// The current smoothed, unwrapped heading in degrees. `nil` until the first reading.
    private(set) var value: Double?

    /// Feeds a new raw heading (any range) and returns the updated smoothed heading.
    ///
    /// - Parameter smooths: Pass `false` for a heading that is already smooth (gyro-fused): it's
    ///   then only unwrapped, so it adds no lag.
    @discardableResult
    mutating func update(with heading: Double, smooths: Bool = true) -> Double {
        guard let current = value else {
            let initial = AngleMath.normalized(heading)
            value = initial
            return initial
        }
        let delta = AngleMath.signedDifference(from: current, to: heading)
        let next = current + delta * (smooths ? Self.gain(for: delta) : 1)
        value = next
        return next
    }

    mutating func reset() {
        value = nil
    }

    /// Fraction of the remaining delta to apply for this sample.
    static func gain(for delta: Double) -> Double {
        let magnitude = abs(delta)
        // 0.18 at rest (kills ±1–2° jitter), ramping to 1.0 for turns of 30° or more.
        return min(1, 0.18 + 0.82 * min(1, magnitude / 30))
    }
}
