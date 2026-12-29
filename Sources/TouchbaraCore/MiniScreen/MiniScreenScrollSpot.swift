import CoreGraphics

/// The screen spot a swipe scrolls at. A spot inside the mini screen panel's frame, grown by `panelMargin` on every
/// side, would post the scroll onto the panel, which takes no scroll, so such a spot moves to the nearest free
/// point beside that area. Pure: the caller passes the target window's bounds, the panel's frame, the display
/// frames and the cover test.
public enum MiniScreenScrollSpot {
    /// The gap kept between the mini screen panel and a scroll spot, in points. The excluded area is the panel's frame
    /// grown by this much on each side, and its edge counts as inside it.
    public static let panelMargin: CGFloat = 8

    /// The spot a swipe on a window with the `target` bounds scrolls at, for a touch whose mapped spot is `spot`,
    /// in whole points.
    ///
    /// - A spot outside the excluded area is kept, unless `isCovered` says a window above the target covers it.
    ///   Then the result is nil.
    /// - A spot inside the excluded area moves to one of four candidates. Each lies one whole point beyond a side
    ///   of the excluded area, and keeps the spot's other coordinate: left, above, right, below, in that order. A
    ///   candidate is kept only when it lies inside `target`, inside one of `displays`, and is not covered. The
    ///   nearest kept candidate wins, and a tie goes to the first in that order.
    /// - When no candidate is kept, the result is nil, and the swipe scrolls nothing. The tap on the window still
    ///   raises it.
    ///
    /// - Parameters:
    ///   - spot: the mapped spot, in top-left global points.
    ///   - target: the target window's bounds, in top-left global points.
    ///   - panel: the mini screen panel's frame in the same space, or nil when there is no panel.
    ///   - displays: the frames of the active displays.
    ///   - isCovered: whether a window above the target covers a point.
    public static func choose(
        spot: CGPoint, target: CGRect, panel: CGRect?, displays: [CGRect], isCovered: (CGPoint) -> Bool
    ) -> CGPoint? {
        let start = wholePoint(spot)
        guard let area = excludedArea(panel: panel), holds(area, start) else {
            return isCovered(start) ? nil : start
        }
        let kept = beside(area, of: start).filter { candidate in
            target.contains(candidate) && displays.contains { $0.contains(candidate) }
                && !isCovered(candidate)
        }
        return kept.min { start.distance(to: $0) < start.distance(to: $1) }
    }

    /// The panel's frame grown by `panelMargin` on every side, or nil when there is no panel or the panel is empty.
    private static func excludedArea(panel: CGRect?) -> CGRect? {
        guard let panel, !panel.isEmpty else { return nil }
        return panel.insetBy(dx: -panelMargin, dy: -panelMargin)
    }

    /// Whether `point` lies in `area`, its edges included.
    private static func holds(_ area: CGRect, _ point: CGPoint) -> Bool {
        point.x >= area.minX && point.x <= area.maxX && point.y >= area.minY && point.y <= area.maxY
    }

    /// The four candidates beside `area`, one whole point beyond each side, in the order left, above, right, below.
    /// Each keeps the spot's other coordinate.
    private static func beside(_ area: CGRect, of start: CGPoint) -> [CGPoint] {
        [
            CGPoint(x: area.minX - 1, y: start.y),
            CGPoint(x: start.x, y: area.minY - 1),
            CGPoint(x: area.maxX + 1, y: start.y),
            CGPoint(x: start.x, y: area.maxY + 1)
        ].map(wholePoint)
    }

    /// The point rounded to whole points, halves away from zero.
    private static func wholePoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x.rounded(), y: point.y.rounded())
    }
}
