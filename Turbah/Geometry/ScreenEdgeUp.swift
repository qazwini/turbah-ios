/// Which of the device's edges is at the top of the screen, as the interface is rotated.
///
/// A compass measures where the top of the screen points. On iPad the interface can rotate, so
/// "top" may be the device's side or bottom edge, and the heading must be measured along that
/// edge instead.
nonisolated enum ScreenEdgeUp: Equatable, Sendable {
    /// Portrait: the device's top edge.
    case top
    /// Landscape with the device's right edge up (home side on the right).
    case right
    /// Upside-down portrait.
    case bottom
    /// Landscape with the device's left edge up.
    case left
}
