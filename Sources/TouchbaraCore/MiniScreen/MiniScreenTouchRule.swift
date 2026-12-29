import CoreGraphics

/// What a touch on the map needs to know about the windows: the window under a map point, and whether a window
/// above a target covers a screen spot. The app builds it from the outlines and the stacking, and the tests use a stub.
public protocol MiniScreenTouchSurface {
    /// The window that a touch at `point` on the map lands on, or nil for empty ground.
    func target(atMapPoint point: CGPoint) -> MiniScreenTarget?
    /// Whether a window above `target` covers the screen point `spot`, so a swipe there must not scroll anything.
    func isCovered(_ spot: CGPoint, above target: MiniScreenTarget) -> Bool
    /// The screen spot a swipe on `target` scrolls at, for a touch whose spot is `spot`: `spot` itself, or the nearest
    /// free spot beside the mini screen panel (see `MiniScreenScrollSpot`). Nil when no spot is free, so nothing scrolls.
    func scrollSpot(for spot: CGPoint, above target: MiniScreenTarget) -> CGPoint?
}

/// How the swipe under way on the map is going.
public enum MiniScreenSwipe: Equatable, Sendable {
    /// No swipe: no finger is down, or it has not moved far enough yet to be one.
    case none
    /// A swipe that scrolls nothing, because its spot is covered, on empty ground, or has no free spot beside the
    /// panel. The panel shows the trail only.
    case trailOnly
    /// An accepted swipe that scrolls its target. The panel shows the trail, and the on-screen dot follows the finger.
    case scrolling
}

/// The touch rules of the mini screen map. A tap raises the window it lands on when the finger lifts, unless the touch
/// stopped a coast. A swipe scrolls the window under the point where the touch began, at the scroll spot the surface
/// gives, and a swipe with no free scroll spot scrolls nothing.
/// Pure: the caller passes each touch event with the surface as it stands at that moment.
public struct MiniScreenTouchRule {
    /// Where the single touch on the map is in its life.
    private enum Phase {
        /// No touch on the map.
        case idle
        /// A finger is down and has not moved far enough to be a swipe. The spot is fixed here, from the point
        /// where the finger went down. `stoppedCoast` is true when this touch stopped a coast, so its tap raises
        /// nothing.
        case pressing(start: CGPoint, spot: CGPoint, target: MiniScreenTarget?, stoppedCoast: Bool)
        /// A swipe that scrolls nothing, because its spot is covered or on empty ground.
        case trailOnly
        /// An accepted swipe, scrolling its target from the last map point the finger reached.
        case scrolling(last: CGPoint, target: MiniScreenTarget)
    }

    private let projection: MiniScreenProjection
    private let threshold: CGFloat
    private var phase = Phase.idle

    /// A rule on `projection` where a movement of `threshold` map points or more is a swipe.
    public init(projection: MiniScreenProjection, threshold: CGFloat) {
        self.projection = projection
        self.threshold = threshold
    }

    /// The swipe under way, for the panel's trail and for the on-screen dot.
    public var swipe: MiniScreenSwipe {
        switch phase {
        case .idle, .pressing: return .none
        case .trailOnly: return .trailOnly
        case .scrolling: return .scrolling
        }
    }

    /// A finger goes down at `point` on the map. The window it lands on, and the spot, are fixed now. A second
    /// finger while one is down is ignored. `stoppedCoast` is true when this touch stopped a coast: its tap raises
    /// nothing, and a drag from it still swipes.
    public mutating func began(
        at point: CGPoint, on surface: some MiniScreenTouchSurface, stoppedCoast: Bool = false
    ) -> [MiniScreenCommand] {
        guard case .idle = phase else { return [] }
        let spot = projection.screenPoint(fromMap: point)
        phase = .pressing(
            start: point, spot: spot, target: surface.target(atMapPoint: point), stoppedCoast: stoppedCoast)
        return []
    }

    /// The finger moves to `point`. Nothing happens until the finger has moved past the threshold.
    public mutating func moved(to point: CGPoint, on surface: some MiniScreenTouchSurface)
        -> [MiniScreenCommand]
    {
        switch phase {
        case .idle, .trailOnly:
            return []
        case .pressing(let start, let spot, let target, _):
            guard start.distance(to: point) >= threshold else { return [] }
            return startSwipe(start: start, spot: spot, target: target, to: point, on: surface)
        case .scrolling(let last, let target):
            guard point != last else { return [] }
            phase = .scrolling(last: point, target: target)
            return [.scroll(delta: scaledMovement(from: last, to: point))]
        }
    }

    /// The finger lifts at `point`. A tap that stayed under the threshold raises its window, unless the touch stopped
    /// a coast. Otherwise the last movement is applied and an accepted swipe ends. A swipe never raises a window.
    public mutating func ended(at point: CGPoint, on surface: some MiniScreenTouchSurface)
        -> [MiniScreenCommand]
    {
        switch phase {
        case .idle, .trailOnly:
            phase = .idle
            return []
        case .pressing(let start, _, let target, let stoppedCoast) where start.distance(to: point) < threshold:
            phase = .idle
            return stoppedCoast ? [] : raise(target)
        case .pressing, .scrolling:
            var commands = moved(to: point, on: surface)
            if case .scrolling = phase {
                commands.append(.endSwipe)
            }
            phase = .idle
            return commands
        }
    }

    /// The touch is cancelled. An accepted swipe is cut short, so it does not coast, and nothing is raised.
    public mutating func cancelled() -> [MiniScreenCommand] {
        var commands: [MiniScreenCommand] = []
        if case .scrolling = phase {
            commands = [.cancelSwipe]
        }
        phase = .idle
        return commands
    }

    /// The finger has moved past the threshold. The swipe is accepted unless its spot is on empty ground, is covered,
    /// or has no free scroll spot beside the panel. The first scroll covers the whole movement from the touch-down
    /// point, so the content has no lag behind the finger.
    private mutating func startSwipe(
        start: CGPoint, spot: CGPoint, target: MiniScreenTarget?, to point: CGPoint,
        on surface: some MiniScreenTouchSurface
    ) -> [MiniScreenCommand] {
        guard let target, let scrollAt = surface.scrollSpot(for: spot, above: target) else {
            phase = .trailOnly
            return []
        }
        phase = .scrolling(last: point, target: target)
        return [
            .beginSwipe(target: target, spot: scrollAt),
            .scroll(delta: scaledMovement(from: start, to: point))
        ]
    }

    /// The command for a tap on `target`: a raise, or nothing on empty ground.
    private func raise(_ target: MiniScreenTarget?) -> [MiniScreenCommand] {
        guard let target else { return [] }
        return [.raise(target)]
    }

    /// The screen movement between two map points: the map movement times the scale.
    private func scaledMovement(from start: CGPoint, to end: CGPoint) -> CGVector {
        CGVector(dx: (end.x - start.x) * projection.scale, dy: (end.y - start.y) * projection.scale)
    }

}

extension CGPoint {
    /// The straight-line distance from this point to `other`, in points.
    func distance(to other: CGPoint) -> CGFloat {
        let deltaX = other.x - x
        let deltaY = other.y - y
        return (deltaX * deltaX + deltaY * deltaY).squareRoot()
    }
}
