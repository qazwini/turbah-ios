import Foundation

/// Estimates where true north lies inside an ARKit world.
///
/// An AR session running with `.gravity` world alignment knows "down" precisely, and tracks its
/// own rotation with almost no drift — but its yaw is arbitrary. The compass knows true north,
/// but every individual reading is noisy (±5–15°) and briefly lags behind fast motion.
///
/// Each sample pairs the camera's yaw in the AR world with the compass heading taken at the same
/// moment. Their difference is the *offset* between the two frames. Because ARKit's yaw is
/// stable, that offset should be constant, so averaging many samples (weighted by the compass's
/// reported accuracy) cancels out the compass noise and converges on a much better north than
/// any single reading — or than ARKit's own one-shot `.gravityAndHeading` alignment.
///
/// Conventions: AR world yaw is measured in degrees clockwise (seen from above) from the world's
/// −Z axis toward +X, the same handedness as compass bearings. So a direction with world yaw `w`
/// has compass bearing `w + offset`.
nonisolated struct NorthEstimator: Equatable, Sendable {
    struct Sample: Equatable, Sendable {
        /// `compassHeading − worldYaw`, in degrees.
        var offset: Double
        var weight: Double
    }

    struct Estimate: Equatable, Sendable {
        /// Add to an AR world yaw to get a compass bearing.
        var offset: Double
        /// Circular standard deviation of the weighted samples, in degrees.
        var spread: Double
        var sampleCount: Int
    }

    /// Maximum samples kept. Older samples are discarded so the estimate can adapt.
    var capacity = 240
    /// Samples required before the estimate is considered reliable.
    var minimumSamples = 25
    /// Maximum circular spread (degrees) for the estimate to be considered reliable.
    var maximumSpread: Double = 12
    /// Compass readings with a worse reported accuracy (degrees) are ignored.
    /// iOS often reports ~30° while the phone is upright; the inverse-variance weighting already
    /// discounts these, so only reject readings that are truly poor.
    var maximumHeadingAccuracy: Double = 45

    private(set) var samples: [Sample] = []

    /// Records one paired observation. Returns `false` if the sample was rejected.
    @discardableResult
    mutating func addSample(worldYaw: Double, compassHeading: Double, headingAccuracy: Double) -> Bool {
        // CoreLocation reports a negative accuracy when the heading is invalid.
        guard headingAccuracy >= 0, headingAccuracy <= maximumHeadingAccuracy else { return false }

        // Accuracy is roughly a standard deviation, so weight by inverse variance.
        // Clamp so a reported "1°" doesn't drown everything else out.
        let sigma = max(headingAccuracy, 4)
        let sample = Sample(
            offset: AngleMath.normalized(compassHeading - worldYaw),
            weight: 1 / (sigma * sigma)
        )
        samples.append(sample)
        if samples.count > capacity {
            samples.removeFirst(samples.count - capacity)
        }
        return true
    }

    mutating func reset() {
        samples.removeAll()
    }

    /// The current weighted circular mean of all samples, or `nil` with no samples.
    var estimate: Estimate? {
        guard !samples.isEmpty else { return nil }
        var sumSin = 0.0
        var sumCos = 0.0
        var sumWeight = 0.0
        for sample in samples {
            let radians = AngleMath.radians(sample.offset)
            sumSin += sample.weight * sin(radians)
            sumCos += sample.weight * cos(radians)
            sumWeight += sample.weight
        }
        let mean = AngleMath.normalized(AngleMath.degrees(atan2(sumSin, sumCos)))
        // Mean resultant length R ∈ [0, 1]; circular std = sqrt(−2 ln R).
        let resultant = min(1, (sumSin * sumSin + sumCos * sumCos).squareRoot() / sumWeight)
        let spread = resultant > 0 ? AngleMath.degrees((-2 * log(resultant)).squareRoot()) : 180
        return Estimate(offset: mean, spread: spread, sampleCount: samples.count)
    }

    /// Whether enough consistent samples have been collected to trust the estimate.
    var isReliable: Bool {
        guard let estimate else { return false }
        return estimate.sampleCount >= minimumSamples && estimate.spread <= maximumSpread
    }

    /// Calibration progress in `[0, 1]`, for UI.
    var progress: Double {
        min(1, Double(samples.count) / Double(minimumSamples))
    }

    /// Converts a compass bearing into an AR world yaw using the current estimate.
    func worldYaw(forBearing bearing: Double) -> Double? {
        estimate.map { AngleMath.normalized(bearing - $0.offset) }
    }
}
