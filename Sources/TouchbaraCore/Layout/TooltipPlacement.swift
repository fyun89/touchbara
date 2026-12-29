import CoreGraphics

/// Where a tooltip goes: centred above the view it belongs to, below that view when there is no room above, and
/// always inside the screen's visible frame. Pure arithmetic on screen rectangles, which have their origin at the
/// bottom left.
public enum TooltipPlacement {
    /// The rectangle for a tooltip of `size` above `anchor`, kept inside `visibleFrame`. `gap` is the space between
    /// the anchor and the tooltip, in screen points.
    public static func frame(
        above anchor: CGRect, size: CGSize, gap: CGFloat, in visibleFrame: CGRect
    ) -> CGRect {
        let width = min(size.width, visibleFrame.width)
        let height = min(size.height, visibleFrame.height)
        let leftEdge = left(centre: anchor.midX, width: width, in: visibleFrame)
        let bottomEdge = bottom(
            above: anchor.maxY, below: anchor.minY, height: height, gap: gap, in: visibleFrame)
        return CGRect(origin: CGPoint(x: leftEdge, y: bottomEdge), size: CGSize(width: width, height: height))
    }

    /// The left edge of the tooltip: centred on the anchor, then clamped so the whole tooltip stays on the screen.
    private static func left(centre: CGFloat, width: CGFloat, in visibleFrame: CGRect) -> CGFloat {
        let last = max(visibleFrame.minX, visibleFrame.maxX - width)
        return min(max(centre - width / 2, visibleFrame.minX), last)
    }

    /// The bottom edge of the tooltip: above the anchor, and below the anchor when there is no room above.
    private static func bottom(
        above: CGFloat, below: CGFloat, height: CGFloat, gap: CGFloat, in visibleFrame: CGRect
    ) -> CGFloat {
        guard above + gap + height <= visibleFrame.maxY else {
            return below - gap - height
        }
        return above + gap
    }
}
