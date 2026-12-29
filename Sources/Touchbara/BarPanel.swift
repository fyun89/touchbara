import AppKit
import CoreGraphics

/// The bar's window: a borderless, non-activating panel that never becomes key or main, so keystrokes stay with the
/// frontmost app. Its level is one below the Dock's, so the Dock, its magnified icons and its popups draw over the bar.
/// It joins every Space. AppCoordinator hides it while a full screen
/// window covers the bar's display, and while there is no bar display.
final class BarPanel: NSPanel {
    override var canBecomeKey: Bool {
        false
    }

    override var canBecomeMain: Bool {
        false
    }

    /// The private AppKit query that decides whether an `NSGlassEffectView` in this window bends what is behind
    /// it. The bar panel is never key by design, and without this yes the glass stays flat, so the panel answers
    /// yes. It is a method on this subclass only: nothing is swizzled and no system class is changed.
    /// The selector is private and a macOS update may drop it, so `GlassSupport` checks that `NSWindow` still
    /// answers it before glass is offered.
    @objc(_hasActiveAppearanceIgnoringKeyFocus) func hasActiveAppearanceIgnoringKeyFocus() -> Bool {
        true
    }

    static func make() -> BarPanel {
        let panel = BarPanel(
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
        // The ground view paints the colour or the glass of the bar, so the panel itself stays out of the way.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.appearance = NSAppearance(named: .darkAqua)
        return panel
    }
}
