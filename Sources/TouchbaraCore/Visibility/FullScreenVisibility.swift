/// Keeps whether a full screen window covers the bar's display, and reports only the changes, so that the bar's panel is
/// shown or hidden once per change. It starts covered: the bar is shown only after a check finds no full screen window,
/// so it never flashes over a full screen app at launch.
public struct FullScreenVisibility: Equatable, Sendable {
    /// What the panel should do after a change.
    public enum Change: Equatable, Sendable {
        case show
        case hide
    }

    /// True while a full screen window covers the bar's display.
    public private(set) var isCovered = true

    public init() {}

    /// Records the latest check. Returns the change to apply to the panel, or nil when the answer did not change.
    public mutating func update(covered: Bool) -> Change? {
        guard covered != isCovered else { return nil }
        isCovered = covered
        return covered ? .hide : .show
    }
}
