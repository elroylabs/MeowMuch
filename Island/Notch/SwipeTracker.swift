import AppKit

/// Turns a stream of trackpad scroll events into single left/right swipes.
///
/// Each gesture counts at most once, however far the fingers travel, and mostly
/// vertical gestures are ignored so the lap list still scrolls.
struct SwipeTracker {
    /// The way the fingers moved.
    enum Direction { case left, right }

    /// How far the fingers must travel sideways, in points.
    private static let threshold: CGFloat = 40
    /// How far they travel before we decide between sideways and vertical.
    private static let decisionDistance: CGFloat = 8

    private enum State { case undecided, horizontal, finished }
    private var state = State.finished
    private var x: CGFloat = 0
    private var y: CGFloat = 0

    mutating func handle(_ event: NSEvent) -> Direction? {
        // Deltas say which way content moves, so flip them back into finger movement
        // for people who have turned "natural scrolling" off.
        let sign: CGFloat = event.isDirectionInvertedFromDevice ? 1 : -1
        return handle(
            phase: event.phase,
            deltaX: event.scrollingDeltaX * sign,
            deltaY: event.scrollingDeltaY * sign)
    }

    mutating func handle(phase: NSEvent.Phase, deltaX: CGFloat, deltaY: CGFloat) -> Direction? {
        // Ordinary mouse wheels, and the coasting after the fingers lift, have no phase.
        if phase.isEmpty { return nil }
        if phase.contains(.began) {
            state = .undecided
            x = 0
            y = 0
        }
        guard state != .finished else { return nil }
        if !phase.isDisjoint(with: [.ended, .cancelled]) {
            state = .finished
            return nil
        }

        x += deltaX
        y += deltaY
        if state == .undecided, max(abs(x), abs(y)) >= Self.decisionDistance {
            state = abs(x) > abs(y) ? .horizontal : .finished
        }
        guard state == .horizontal, abs(x) >= Self.threshold else { return nil }
        state = .finished
        return x < 0 ? .left : .right
    }
}
