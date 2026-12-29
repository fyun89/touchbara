import CoreGraphics

/// One window of the window list, with the two values the covering rule reads from the window server live: its
/// opacity (`kCGWindowAlpha`) and its sharing state (`kCGWindowSharingState`: 0 none, 1 read-only, 2 read-write).
/// Either is nil when the window server does not give it.
public struct MiniScreenWindowRead: Equatable, Sendable {
    public let window: OnScreenWindow
    public let alpha: Double?
    public let sharingState: Int?

    public init(window: OnScreenWindow, alpha: Double?, sharingState: Int?) {
        self.window = window
        self.alpha = alpha
        self.sharingState = sharingState
    }
}
