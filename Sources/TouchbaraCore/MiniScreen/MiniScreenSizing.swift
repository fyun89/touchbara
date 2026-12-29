import CoreGraphics

/// How wide the mini screen's map may be, and how a grip drag changes it. Pure: the caller passes the display's width.
public enum MiniScreenSizing {
    /// The narrowest map, in points.
    public static let minimumWidth: CGFloat = 100
    /// The widest map, as a share of the display's width: half of it.
    public static let maximumShareOfDisplay: CGFloat = 0.5

    /// `width` held to the limits on a display `displayWidth` points wide. The upper limit wins when the display is
    /// narrower than twice the minimum width.
    public static func clampedWidth(_ width: CGFloat, displayWidth: CGFloat) -> CGFloat {
        min(max(width, minimumWidth), displayWidth * maximumShareOfDisplay)
    }

    /// The map width after a grip drag of `dragX` points from a map `startWidth` wide. The grip is on the strip's side
    /// of the panel, away from the screen edge, so dragging it away from the edge widens the map and dragging it
    /// toward the edge narrows it. The result is held to the limits.
    public static func widthAfterGripDrag(
        startWidth: CGFloat, dragX: CGFloat, side: MiniScreenSide, displayWidth: CGFloat
    ) -> CGFloat {
        let outward = side == .right ? -dragX : dragX
        return clampedWidth(startWidth + outward, displayWidth: displayWidth)
    }
}
