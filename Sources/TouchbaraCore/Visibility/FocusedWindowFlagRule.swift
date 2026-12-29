import CoreGraphics

/// The full screen flag of the focused window, as it bears on the bar's display. Pure: the caller reads the window's frame
/// and, only when the rule asks for it, the flag, so the rule is tested without any real window.
public enum FocusedWindowFlagRule {
    /// The flag to use for the bar's display. Nil when the frame is unknown, since no answer can be given. False when the
    /// frame is not on `display`: such a window cannot cover the bar, so a full screen app on another display must not hide
    /// the bar. Otherwise the window's own flag, which `readFlag` returns, and nil when that read fails.
    public static func flag(frame: CGRect?, display: CGRect, readFlag: () -> Bool?) -> Bool? {
        guard let frame else { return nil }
        guard FullScreenRule.frameIsOnDisplay(frame, display: display) else { return false }
        return readFlag()
    }
}
