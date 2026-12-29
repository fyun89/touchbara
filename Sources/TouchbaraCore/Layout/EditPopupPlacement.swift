import CoreGraphics

/// Where the Edit Bar popup sits beside the bar's row: above the row when the display has room for it there, and
/// below the row when it does not. The group tab strip sits between the bar and the popup, so the popup keeps the
/// distance from the bar that the gap gives and adds the strip's height to it. The room the popup needs above the
/// row counts the strip too, so a strip can send the popup below where the popup alone would fit.
///
/// Pure: the caller passes the bar's row, the display and the sizes, all in top-left global coordinates like the row
/// itself, so the rule holds without a window. Below the row the strip hangs from the row's bottom edge and the popup
/// sits under it, which is the same distance as above.
public enum EditPopupPlacement {
    /// Where the popup goes: the y of its top edge and whether it sits below the bar.
    public struct Position: Equatable, Sendable {
        /// The y of the popup's top edge, in top-left global coordinates.
        public let top: CGFloat
        /// True when the popup sits below the bar, so the strip hangs from the bar's bottom edge.
        public let isBelowBar: Bool

        /// Creates a position from its parts.
        public init(top: CGFloat, isBelowBar: Bool) {
            self.top = top
            self.isBelowBar = isBelowBar
        }
    }

    /// The position of a popup `popupHeight` points tall beside `barRow`, on the display `display`. `gap` is the space
    /// between the bar and the popup, and `stripHeight` the height of the group tab strip between them, which is 0
    /// when the strip does not show. The popup goes above the row unless its top edge would start above the display's
    /// top edge, and then it goes below the row, whatever room there is below.
    public static func position(
        barRow: CGRect, display: CGRect, popupHeight: CGFloat, gap: CGFloat, stripHeight: CGFloat
    ) -> Position {
        let distance = gap + stripHeight
        let top = barRow.minY - distance - popupHeight
        if top >= display.minY {
            return Position(top: top, isBelowBar: false)
        }
        return Position(top: barRow.maxY + distance, isBelowBar: true)
    }
}
