import Foundation

/// Decides whether the user is facing the target, with hysteresis.
///
/// Without hysteresis the "aligned" state flickers on and off at the threshold because compass
/// readings jitter by a degree or two. We require the user to get within `enterThreshold` to
/// become aligned, and drift beyond `exitThreshold` to lose it.
nonisolated struct AlignmentDetector: Equatable, Sendable {
    var enterThreshold: Double = 3
    var exitThreshold: Double = 7

    private(set) var isAligned = false

    /// Updates the state from the signed angular offset (degrees) between heading and target.
    /// Returns `true` when this update transitioned into the aligned state.
    @discardableResult
    mutating func update(offset: Double) -> Bool {
        let magnitude = abs(offset)
        let wasAligned = isAligned
        isAligned = wasAligned ? magnitude <= exitThreshold : magnitude <= enterThreshold
        return isAligned && !wasAligned
    }

    mutating func reset() {
        isAligned = false
    }
}
