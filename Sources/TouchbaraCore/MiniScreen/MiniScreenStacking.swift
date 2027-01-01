import CoreGraphics

/// A window as the stacking rule sees it: where it is on the screen, how opaque it is, whether it lets touches
/// through, and whether it is a full-display overlay. The window list gives these, front to back, and no other part
/// of the window is read.
public struct StackedWindow: Equatable, Sendable {
    /// The window server's number for the window, or nil when the window list gave none.
    public let windowNumber: CGWindowID?
    /// The visible part of the window, in top-left-origin global screen coordinates.
    public let bounds: CGRect
    /// The window's opacity, from 0 for nothing to 1 for fully opaque, or nil when the window list gave none.
    public let alpha: Double?
    /// True only for the on-screen dot, which lets touches through to what is under it. Touchbara's bar, the
    /// mini screen panel and its Settings window are not click-through and cover like any other window.
    public let isClickThrough: Bool
    /// True for a full-display overlay: a window at the Dock's window level or above whose bounds hold
    /// a whole display (see `MiniScreenStacking.isFullDisplayOverlay`). The covering rule does not count
    /// such a window.
    public let isFullDisplayOverlay: Bool

    /// A window with the given number, screen bounds, opacity, click-through flag and full-display overlay flag.
    public init(
        windowNumber: CGWindowID? = nil, bounds: CGRect, alpha: Double?, isClickThrough: Bool = false,
        isFullDisplayOverlay: Bool = false
    ) {
        self.windowNumber = windowNumber
        self.bounds = bounds
        self.alpha = alpha
        self.isClickThrough = isClickThrough
        self.isFullDisplayOverlay = isFullDisplayOverlay
    }

    /// True when this window hides `spot` on its own: it lets no touch through, it is not a full-display overlay, it
    /// holds `spot`, and it is not so faint that what is behind it shows through.
    func covers(_ spot: CGPoint) -> Bool {
        !isClickThrough && !isFullDisplayOverlay && bounds.contains(spot) && hidesWhatIsBehind
    }

    /// True when the window is opaque enough to hide what is behind it: the window list gave no opacity, or
    /// gave one at or above `MiniScreenStacking.minimumCoveringAlpha`. An opacity of 0 is a transparent
    /// overlay, and a window barely opaque does not hide what is behind it.
    private var hidesWhatIsBehind: Bool {
        guard let alpha else { return true }
        return alpha >= MiniScreenStacking.minimumCoveringAlpha
    }
}

/// The stacking rules of the mini screen's map: which outline a touch on the map lands on, and whether a window
/// above the window a touch aims at covers a spot on the screen. Pure: the caller passes the outlines and the
/// window list, and the order of each list is the only thing that says which is above which. Nothing is sorted.
/// The window level is read in one place only, `isFullDisplayOverlay`, which marks the overlays that do not count.
public enum MiniScreenStacking {
    /// The opacity at or above which a window hides what is behind it. A window below it, down to an opacity
    /// of 0, is an overlay that hides nothing. This threshold is the mini screen's covering rule only. The window
    /// read drops a window at alpha 0 for every feature (WindowListReader), so this rule sees only listed windows:
    /// a window between 0 and this value stays in the list, and covers nothing.
    public static let minimumCoveringAlpha: Double = 0.1

    /// The window level of the Dock. A window at this level or above that holds a whole display is a
    /// full-display overlay. Touchbara's bar and dot sit one level below, at 19, so they are never overlays.
    private static let dockLayer = 20

    /// True for a full-display overlay: a window at the Dock's window level or above whose bounds hold one of
    /// `displayFrames` entirely. The window server reports system overlays at these levels that span a display,
    /// such as the Notification Center window at layer 23, and counting them would refuse every swipe on that
    /// display. A window below the Dock's level is not an overlay, even one that holds a whole display, and
    /// neither is one that holds no display entirely. With no display frames, nothing is an overlay.
    public static func isFullDisplayOverlay(layer: Int, bounds: CGRect, displayFrames: [CGRect]) -> Bool {
        layer >= dockLayer && displayFrames.contains { bounds.contains($0) }
    }

    /// The outline a touch at `mapPoint` lands on: the last outline in `outlines` that holds the point, since
    /// the map draws `outlines` back to front, the order `MiniScreenOutlines.build` returns. Nil for a point in
    /// no outline, which is empty ground and raises no window.
    public static func outline(at mapPoint: CGPoint, in outlines: [MiniScreenOutline]) -> MiniScreenOutline? {
        outlines.last { $0.frame.contains(mapPoint) }
    }

    /// True when a window above `target` covers the screen point `spot`, so a swipe there scrolls nothing. A
    /// full-display overlay does not cover (see `isFullDisplayOverlay`). `windows` is front to back, as the window
    /// list gives it, and its order is the stacking order: only the windows before the target can cover the spot.
    /// True when the target has no place in the list, which covers a nil `target`, an empty list and a list that
    /// does not carry the target's number, because what is above the target cannot be worked out then and a swipe
    /// must scroll nothing.
    public static func isCovered(target: CGWindowID?, at spot: CGPoint, in windows: [StackedWindow]) -> Bool {
        guard let target, let index = windows.firstIndex(where: { $0.windowNumber == target }) else {
            return true
        }
        return windows[..<index].contains { $0.covers(spot) }
    }
}
