import CoreGraphics

/// The part of the screen that a touch began on. The map and the grip are named so the notch rule can leave their
/// touches alone. Outside is any other point of the screen.
public enum MiniScreenRegion: Equatable, Sendable {
    /// The map, where a touch is a tap or a swipe.
    case map
    /// The grip at the top of the strip, which resizes the map.
    case grip
    /// The hide control, below the grip. A tap on it hides the panel.
    case hide
    /// The notch. A tap on it, or a move inward, shows the panel.
    case notch
    /// Anywhere else on the screen.
    case outside
}

/// The touches on the hide control and on the notch. A tap on the hide control hides the panel. A tap on the notch,
/// or a notch touch that moves inward, shows it. A touch that began anywhere else is left alone, so a swipe from the
/// map to the screen edge never shows or hides the panel. Pure.
public struct MiniScreenNotchRule {
    /// The control that a followed touch began on.
    private enum Owner {
        case hide
        case notch
    }

    /// The one touch this rule follows, and what it has already done.
    private struct Touch {
        let owner: Owner
        let start: CGPoint
        var hasShown: Bool
    }

    private let side: MiniScreenSide
    private let threshold: CGFloat
    private var touch: Touch?

    /// A rule for the panel on `side`, where a movement of `threshold` points or more is not a tap.
    public init(side: MiniScreenSide, threshold: CGFloat) {
        self.side = side
        self.threshold = threshold
    }

    /// A finger goes down at `point`, in `region`. Only a touch that began on the hide control or on the notch is
    /// followed. Any other touch is ignored until it lifts or is cancelled.
    public mutating func began(at point: CGPoint, in region: MiniScreenRegion) -> [MiniScreenCommand] {
        touch = Self.owner(of: region).map { Touch(owner: $0, start: point, hasShown: false) }
        return []
    }

    /// The finger moves to `point`. A notch touch that has moved `threshold` points inward shows the panel, once.
    public mutating func moved(to point: CGPoint) -> [MiniScreenCommand] {
        guard var current = touch, current.owner == .notch, !current.hasShown,
            inwardDistance(from: current.start, to: point) >= threshold
        else { return [] }
        current.hasShown = true
        touch = current
        return [.showMiniScreen]
    }

    /// The finger lifts at `point`. A touch that stayed under the threshold is a tap: on the hide control it hides
    /// the panel, and on the notch it shows the panel unless a move already did. A touch that moved past the
    /// threshold does nothing on lift.
    public mutating func ended(at point: CGPoint) -> [MiniScreenCommand] {
        defer { touch = nil }
        guard let current = touch, !current.hasShown,
            current.start.distance(to: point) < threshold
        else { return [] }
        switch current.owner {
        case .hide: return [.hideMiniScreen]
        case .notch: return [.showMiniScreen]
        }
    }

    /// The touch is cancelled. Nothing is sent, and a later lift of the same touch is ignored.
    public mutating func cancelled() -> [MiniScreenCommand] {
        touch = nil
        return []
    }

    /// The control that answers a touch which began in `region`, or nil when no control answers it.
    private static func owner(of region: MiniScreenRegion) -> Owner? {
        switch region {
        case .hide: return .hide
        case .notch: return .notch
        case .map, .grip, .outside: return nil
        }
    }

    /// How far `point` has moved from `start` toward the middle of the screen: leftward for the right side, and
    /// rightward for the left side.
    private func inwardDistance(from start: CGPoint, to point: CGPoint) -> CGFloat {
        side == .right ? start.x - point.x : point.x - start.x
    }
}
