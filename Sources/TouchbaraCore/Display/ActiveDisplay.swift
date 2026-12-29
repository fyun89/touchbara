import CoreGraphics

/// One display that is active now, with the facts the bar's display choice needs. The system layer fills it in from Core
/// Graphics. `frame` is in top-left-origin global coordinates, the same space as the window list and the Dock's rect.
public struct ActiveDisplay: Equatable, Sendable {
    /// The Core Graphics display id.
    public let id: CGDirectDisplayID
    /// True for the display built into the MacBook, the one the lid covers.
    public let isBuiltIn: Bool
    /// The display's bounds in top-left-origin global coordinates.
    public let frame: CGRect
    /// True when the display is in a mirror set, as the source of a mirror or as a copy of another display.
    public let isMirrored: Bool
    /// True for the display that holds the menu bar. The bar's choice does not depend on it.
    public let isMain: Bool

    public init(id: CGDirectDisplayID, isBuiltIn: Bool, frame: CGRect, isMirrored: Bool, isMain: Bool) {
        self.id = id
        self.isBuiltIn = isBuiltIn
        self.frame = frame
        self.isMirrored = isMirrored
        self.isMain = isMain
    }
}
