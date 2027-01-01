import CoreGraphics

/// How the General tab's Settings window fits its screen. The tab has a height of its own. On a screen whose visible
/// height is shorter than the window with its chrome, the window takes the room the screen leaves under that chrome,
/// and the tab scrolls the rest. Pure: the caller reads the tab's height, the window's chrome (the frame's height less
/// its content height) and the visible frame of its screen, and puts the returned frame on the window. The caller also
/// asks the tab for the content height this rule gives, since AppKit sizes a window to the height its tab asks for, and
/// a frame set alone is undone by the next layout. Rectangles are in AppKit's global coordinates, where y grows upward,
/// so the top edge of a frame is its `maxY`.
public enum SettingsWindowFit {
    /// The content height the window takes on a screen whose visible height is `visibleScreenHeight`: the tab's own
    /// height when the window with `chromeHeight` fits that visible height, and otherwise the room the screen leaves
    /// under the chrome. The room is never below zero.
    public static func contentHeight(
        tabHeight: CGFloat, chromeHeight: CGFloat, visibleScreenHeight: CGFloat
    ) -> CGFloat {
        let room = max(0, visibleScreenHeight - chromeHeight)
        return min(tabHeight, room)
    }

    /// The frame the window takes on its screen, whose visible frame is `visible`. The width and the horizontal place
    /// of `window` are kept, and its height is the chrome plus the content height the screen allows. On a screen the
    /// whole tab fits, the window keeps its top edge and its place, as AppKit sizes it, so a taller screen changes
    /// nothing. On a short screen the top edge stays where it is unless it is above the visible frame, and the bottom
    /// edge is never below the visible frame, so the window is moved until it sits inside the visible frame.
    public static func frame(
        of window: CGRect, tabHeight: CGFloat, chromeHeight: CGFloat, visible: CGRect
    ) -> CGRect {
        let content = contentHeight(
            tabHeight: tabHeight, chromeHeight: chromeHeight, visibleScreenHeight: visible.height)
        let height = chromeHeight + content
        guard content < tabHeight else {
            return CGRect(x: window.minX, y: window.maxY - height, width: window.width, height: height)
        }
        let top = min(window.maxY, visible.maxY)
        let bottom = max(top - height, visible.minY)
        return CGRect(x: window.minX, y: bottom, width: window.width, height: height)
    }
}
