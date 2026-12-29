import AppKit
import CoreGraphics
import TouchbaraCore
import TouchbaraSystem

/// Shortens the focused window of the frontmost app when it runs into the bar, or when the bar rises over it.
/// The decisions come from Core's `WindowNudger`. This service reads the window, sets its height, and reports
/// each result to it.
final class WindowNudgeService {
    /// The last failed nudge, for the menu. Nil after a pass that worked.
    private(set) var problem: String?
    private let accessor: FocusedWindowAccessor
    private var nudger = WindowNudger()

    /// The accessor is passed in, so the window reads and the visibility check share one pause after a timeout.
    init(accessor: FocusedWindowAccessor) {
        self.accessor = accessor
    }

    /// One pass. Called every 0.5 s while the nudger is on. `bar` is the bar's row and `screen` is the bar's display, both
    /// in top-left global coordinates. A pass with nothing to shorten is a success, so it clears the message too.
    /// Main thread only.
    func tick(bar: CGRect, screen: CGRect) {
        // Buttons are checked before and after the window read. A button down at either end may mean the
        // window was read during a drag or a resize. The nudger then notes the window only when it has no
        // note yet and is clear of the bar (WindowNudger.noteSettled).
        let buttonsDownBefore = NSEvent.pressedMouseButtons != 0
        guard AccessibilityPermission.isTrusted, let focused = accessor.focusedWindow() else {
            problem = nil
            return
        }
        let mouseButtonsDown = buttonsDownBefore || NSEvent.pressedMouseButtons != 0
        guard
            let target = nudger.frameToApply(
                for: focused.window, bar: bar, mainScreen: screen, mouseButtonsDown: mouseButtonsDown)
        else {
            nudger.noteSettled(focused.window, mouseButtonsDown: mouseButtonsDown, bar: bar)
            problem = nil
            return
        }
        do {
            let size = CGSize(width: focused.window.frame.width, height: target.height)
            try accessor.setSize(size, of: focused)
            problem = nil
        } catch {
            problem = error.touchbaraMessage
        }
        let actual = accessor.currentFrame(of: focused) ?? focused.window.frame
        nudger.recordResult(for: focused.window, bar: bar, actualFrame: actual)
    }

    /// Forgets the windows of `processID`, an app that has quit, so that no record is kept for it. Main thread only.
    func forgetApp(processID: pid_t) {
        nudger.forget(processID: processID)
    }
}
