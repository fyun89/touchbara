import CoreGraphics
import Foundation

/// A window as the nudger sees it. The frame is in top-left-origin global coordinates.
public struct NudgeWindow: Equatable, Sendable {
    /// The process id given to a window whose owning process is not known.
    public static let noProcessID: pid_t = 0

    public let id: Int
    public let frame: CGRect
    /// False for panels, sheets and other non-standard windows, which are never touched.
    public let isStandard: Bool
    public let isFullScreen: Bool
    /// The process that owns the window, so that its records can be forgotten when that process quits.
    public let processID: pid_t

    public init(
        id: Int, frame: CGRect, isStandard: Bool, isFullScreen: Bool,
        processID: pid_t = NudgeWindow.noProcessID
    ) {
        self.id = id
        self.frame = frame
        self.isStandard = isStandard
        self.isFullScreen = isFullScreen
        self.processID = processID
    }
}
