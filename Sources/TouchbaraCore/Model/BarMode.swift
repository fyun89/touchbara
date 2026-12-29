/// What the bar shows: one group of the config, or the App Touch Bar.
public enum BarMode: Equatable, Sendable {
    /// The group with this id.
    case group(GroupID)
    /// The frontmost app's own Touch Bar, drawn by the mirror. Unreachable: macOS 27 blocks the mirror (error 1000), so no
    /// menu item, layer button or config item switches to it.
    case appTouchBar
}
