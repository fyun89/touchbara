import AppKit

/// Keeps keyboard focus off the controls under an edit overlay. The overlay takes the mouse, but a control can still
/// take focus from the Tab key or a click on the keyboard path, so each control refuses it while editing.
public enum EditFocusGuard {
    /// Makes every control in `view` and in its subviews refuse first responder. Controls outside `view` are not changed.
    public static func refuseFocus(in view: NSView) {
        (view as? NSControl)?.refusesFirstResponder = true
        for subview in view.subviews {
            refuseFocus(in: subview)
        }
    }
}
