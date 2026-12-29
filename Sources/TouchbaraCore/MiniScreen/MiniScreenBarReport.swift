import CoreGraphics

extension MiniScreenBar {
    /// The bar as the mini screen follows it, or nil when there is no bar to follow: the bar is hidden by a
    /// full screen window, or there is no display to show it on. The display and the row pass through
    /// unchanged, since the bar's row and the display frame are already top-left global points.
    public static func reported(display: CGRect?, row: CGRect, isHidden: Bool) -> MiniScreenBar? {
        guard !isHidden, let display else { return nil }
        return MiniScreenBar(display: display, row: row)
    }
}
