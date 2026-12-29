/// Picks the display the bar is drawn on: the built-in display of the MacBook. Pure: the caller reads the active displays.
///
/// The bar stays on the built-in display even when an external display holds the menu bar, and the menu bar and the Dock
/// stay where they are. With no built-in display active (the lid is closed), or with the built-in display mirrored, there
/// is no display to draw on, so the answer is nil and the bar is hidden.
public enum BuiltInDisplayRule {
    /// The built-in display, or nil when none is active or the built-in display is mirrored. A Mac has at most one built-in
    /// display. The order of the list and the `isMain` flag do not change the answer.
    public static func barDisplay(in displays: [ActiveDisplay]) -> ActiveDisplay? {
        guard let builtIn = displays.first(where: { $0.isBuiltIn }), !builtIn.isMirrored else { return nil }
        return builtIn
    }
}
