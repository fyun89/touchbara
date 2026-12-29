import CoreGraphics
import Foundation

/// A window on screen as the window list reports it. Only the owning process, its name, the window level, the bounds
/// and the window number are kept, so no window title is held here.
public struct OnScreenWindow: Equatable, Sendable {
    /// The process that owns the window.
    public let ownerPID: pid_t
    /// The name of the owning process, as the window server gives it, or nil when it is not given. This is a process
    /// name, never a window title.
    public let ownerName: String?
    /// The window level. Ordinary windows, and full screen windows of apps, are at level 0.
    public let layer: Int
    /// The bounds in top-left-origin global coordinates, the same space as the display's bounds.
    public let bounds: CGRect
    /// The window server's number for the window, or nil when the list gives none.
    public let windowNumber: CGWindowID?

    public init(
        ownerPID: pid_t, ownerName: String? = nil, layer: Int, bounds: CGRect, windowNumber: CGWindowID? = nil
    ) {
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.layer = layer
        self.bounds = bounds
        self.windowNumber = windowNumber
    }
}
