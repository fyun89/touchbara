/// Whether the bar is hidden. Pure: the caller passes the display the bar was chosen for and whether a full screen window
/// covers that display, so the rule is tested without any real display.
public enum BarHiddenRule {
    /// True when there is no bar display (the lid is closed, or the built-in display is mirrored), or when a full screen
    /// window covers the bar's display. The bar shows only on an uncovered bar display.
    public static func isHidden(barDisplay: ActiveDisplay?, fullScreenCovered: Bool) -> Bool {
        barDisplay == nil || fullScreenCovered
    }
}
