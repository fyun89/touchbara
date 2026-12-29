import CoreGraphics

/// The window a touch on the mini screen stands for: its window number, or nil when the window list gave none, and the
/// process that owns it.
public struct MiniScreenTarget: Equatable, Sendable {
    /// The window server's number for the window, or nil when the window list gave none.
    public let windowNumber: CGWindowID?
    /// The process that owns the window.
    public let ownerPID: pid_t

    /// A target for the window `windowNumber` owned by the process `ownerPID`.
    public init(windowNumber: CGWindowID?, ownerPID: pid_t) {
        self.windowNumber = windowNumber
        self.ownerPID = ownerPID
    }
}

/// What the mini screen asks the rest of the app to do. A gesture on the map yields only raise, beginSwipe, scroll,
/// endSwipe and cancelSwipe. There is no click or key case, so a gesture cannot send either.
public enum MiniScreenCommand: Equatable, Sendable {
    /// Bring the target window to the front, and make its app the front app.
    case raise(MiniScreenTarget)
    /// Begin a swipe that scrolls the target, with the scroll posted at the screen point `spot`.
    case beginSwipe(target: MiniScreenTarget, spot: CGPoint)
    /// Scroll the swipe's spot by a movement in screen points, in the direction the finger moved.
    case scroll(delta: CGVector)
    /// End the swipe that `beginSwipe` began.
    case endSwipe
    /// Cut short the swipe that `beginSwipe` began, when the system cancels its touch. Unlike `endSwipe`, no coast
    /// follows, so the swipe stops where it is.
    case cancelSwipe
    /// Slide the panel in from the screen edge.
    case showMiniScreen
    /// Slide the panel out to the screen edge, leaving the notch.
    case hideMiniScreen
    /// Set the map's width, in map points.
    case resize(width: CGFloat)
}
