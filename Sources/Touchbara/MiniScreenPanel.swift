import AppKit
import CoreGraphics

/// The mini screen's window: a borderless, non-activating panel above the Touchbara bar that pictures the
/// screen's windows. It never becomes key or main, so keystrokes stay with the frontmost app and Touchbara
/// never activates. Its level is one below the Dock's, so the Dock, its magnified icons and its popups draw
/// over it, and it joins every Space. The class draws and drives nothing and holds no map: one instance is
/// the panel and a second one is the notch strip at the screen edge. Main thread only.
final class MiniScreenPanel: NSPanel {
    /// Never yes: the panel takes no keystrokes, so typing stays with the app in front of Touchbara.
    override var canBecomeKey: Bool {
        false
    }

    /// Never yes: the panel is never the main window, and becoming main would activate Touchbara.
    override var canBecomeMain: Bool {
        false
    }

    /// Builds the window with the flags the bar's window has: borderless, non-activating, floating, one
    /// level below the Dock's, in every Space, kept when it closes, dark and without a shadow. The window takes
    /// the mouse and the touches over its frame from its first frame, so nothing behind it gets them.
    static func make() -> MiniScreenPanel {
        let panel = MiniScreenPanel(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.hasShadow = false
        // The content view paints the ground of the panel, so the panel itself stays out of the way.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.ignoresMouseEvents = false
        return panel
    }
}
