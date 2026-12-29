import AppKit
import CoreGraphics
import TouchbaraCore

/// Builds the planner's `DockEnvironment` from the Dock preferences, the bar's display and the Dock's rect.
public enum DockEnvironmentReader {
    /// The main display's frame in top-left-origin global coordinates. The main display holds the menu bar, and AppKit's
    /// global coordinates are anchored to it, so its height converts a row to an AppKit frame. It is not the bar's display.
    public static func mainScreenFrame() -> CGRect {
        CGDisplayBounds(CGMainDisplayID())
    }

    /// The height the Dock takes at the bottom of `display`, in points. Zero when the Dock is hidden, sits on a side or the
    /// top, or sits on another display, because the usable area then reaches the bottom edge. Zero too when AppKit has no
    /// screen for `display`.
    public static func bottomInset(on display: ActiveDisplay) -> CGFloat {
        let matching = NSScreen.screens.first(where: { displayID(of: $0) == display.id })
        guard let screen = matching else { return 0 }
        return screen.visibleFrame.minY - screen.frame.minY
    }

    /// The display id AppKit keeps for a screen.
    private static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        screen.cgDirectDisplayID
    }

    /// The environment for a Dock rect. The Dock counts as on the bar's display when the middle of its rect lies on that
    /// display, as decided by `isOnScreen`. With no bar display (nil) the Dock never counts, so no reservation is made.
    public static func environment(
        dockRect: CGRect, barDisplay: ActiveDisplay?, preferences: DockPreferences = DockPreferences.current()
    ) -> DockEnvironment {
        DockEnvironment(
            edge: preferences.edge,
            autohide: preferences.autohide,
            isOnMainScreen: barDisplay.map { isOnScreen(dockRect: dockRect, screen: $0.frame) } ?? false,
            screenFrame: barDisplay?.frame ?? .zero)
    }

    /// True when the middle of `dockRect` lies on `screen`. The left, right and bottom edges count as on the screen,
    /// and the top edge does not. An auto-hidden Dock has no height, so its middle sits on the bottom edge, which must
    /// count. A display stacked above the screen shares the top edge, so that edge must not count, or a Dock on that
    /// display would read as being on this screen. Coordinates are top-left origin.
    static func isOnScreen(dockRect: CGRect, screen: CGRect) -> Bool {
        let x = dockRect.midX
        let y = dockRect.midY
        return x >= screen.minX && x <= screen.maxX && y > screen.minY && y <= screen.maxY
    }
}
