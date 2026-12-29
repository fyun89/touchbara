import CoreGraphics
import Foundation

/// Decides whether a full screen window covers the bar's display, so that the bar hides. Pure: the caller reads the
/// window list and the display, so the rule is tested without any real window.
public enum FullScreenRule {
    /// How far an edge may fall short of the display's edge, in points, so that rounding in the reported bounds does
    /// not decide the answer.
    public static let edgeTolerance: CGFloat = 1

    /// True when a window of another process, at the normal window level, spans the full width of `display`, reaches its
    /// bottom edge and starts at its top edge, where the menu bar and the notch are. A window that stops above the Dock
    /// is only maximised, and so is one that starts below the menu bar.
    public static func coversDisplay(_ display: CGRect, windows: [OnScreenWindow], ownPID: pid_t) -> Bool {
        windows.contains { window in
            spansDisplayWidthToBottom(window, of: display, ownPID: ownPID)
                && window.bounds.minY <= display.minY + edgeTolerance
        }
    }

    /// True for a window of a process other than `ownPID`, at the normal window level, that spans the full width of `display`
    /// and reaches its bottom edge. Each rule adds its own top-edge clause to this one.
    private static func spansDisplayWidthToBottom(
        _ window: OnScreenWindow, of display: CGRect, ownPID: pid_t
    ) -> Bool {
        window.ownerPID != ownPID
            && window.layer == 0
            && window.bounds.minX <= display.minX + edgeTolerance
            && window.bounds.maxX >= display.maxX - edgeTolerance
            && window.bounds.maxY >= display.maxY - edgeTolerance
    }

    /// The owner and the layer of the menu bar's own window. macOS keeps that window on screen while a browser is in true
    /// full screen, and the window server reports it under this owner name on the macOS build the rule was measured on.
    private static let menuBarOwner = "MenuBarAgent"
    private static let menuBarLayer = 25

    /// True when the menu bar's window is on screen, and a window of another process at the normal window level spans the
    /// full width of `display`, reaches its bottom edge, and starts at or below the bottom edge of that menu bar window. A
    /// browser in true full screen matches while the menu bar window is on screen, though it starts below the top edge. A
    /// zoomed browser with the same geometry does not match, because the menu bar window is then not on screen.
    public static func coversBelowMenuBar(
        _ display: CGRect, windows: [OnScreenWindow], ownPID: pid_t
    ) -> Bool {
        guard let menuBarEdge = lowestMenuBarEdge(of: display, windows: windows) else { return false }
        return windows.contains { window in
            spansDisplayWidthToBottom(window, of: display, ownPID: ownPID)
                && window.bounds.minY >= menuBarEdge - edgeTolerance
        }
    }

    /// True when the centre of `frame` lies on `display`. A full screen window lies on one display, so its centre says which
    /// display it is on. A window that straddles two displays counts for the one its centre is on.
    public static func frameIsOnDisplay(_ frame: CGRect, display: CGRect) -> Bool {
        display.contains(CGPoint(x: frame.midX, y: frame.midY))
    }

    /// The bottom edge of the lowest menu bar window at the top of `display`, or nil when no such window is on screen.
    private static func lowestMenuBarEdge(of display: CGRect, windows: [OnScreenWindow]) -> CGFloat? {
        windows
            .filter { isMenuBarWindow($0, of: display) }
            .map { $0.bounds.maxY }
            .max()
    }

    /// True for the menu bar's own window: the menu bar owner's window at the menu bar layer, at the top edge of `display`.
    private static func isMenuBarWindow(_ window: OnScreenWindow, of display: CGRect) -> Bool {
        window.layer == menuBarLayer
            && window.ownerName == menuBarOwner
            && window.bounds.intersects(display)
            && window.bounds.minY <= display.minY + edgeTolerance
    }
}
