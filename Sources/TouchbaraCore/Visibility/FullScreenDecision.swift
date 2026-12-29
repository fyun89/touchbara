/// Combines the full screen signals into the one answer the bar uses: whether a full screen window covers the bar's display.
/// Pure: the caller reads the window list and the display; the Accessibility flag is passed lazily, so the rule is tested
/// without a window.
public enum FullScreenDecision {
    /// True when the bar should hide. The geometry verdict from `FullScreenRule.coversDisplay` and the menu bar window
    /// verdict from `FullScreenRule.coversBelowMenuBar` count without Accessibility, and when either is true the flag is
    /// not read. Otherwise the AXFullScreen flag is read, and counts when true, only while Accessibility is granted. A flag
    /// that could not be read (nil), or that the accessor reports for a window not on the bar's display, adds nothing.
    public static func isCovered(
        geometryCovers: Bool, belowMenuBarCovers: Bool, axFullScreen: @autoclosure () -> Bool?,
        accessibilityGranted: Bool
    ) -> Bool {
        if geometryCovers || belowMenuBarCovers { return true }
        return accessibilityGranted && axFullScreen() == true
    }
}
