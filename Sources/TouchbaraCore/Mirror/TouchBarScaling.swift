import CoreGraphics

/// Maps a point in the mirror view to the Touch Bar's own point space. The view's origin is bottom-left, as AppKit
/// draws it; the Touch Bar's origin is top-left. A point outside the view is clamped to the nearest edge first, so a
/// touch past the edge lands on the Touch Bar's edge.
public enum TouchBarScaling {
    /// The Touch Bar point for `viewPoint`, or nil when the view has no width or no height to scale from.
    public static func touchBarPoint(for viewPoint: CGPoint, viewSize: CGSize, touchBarSize: CGSize)
        -> CGPoint?
    {
        guard viewSize.width > 0, viewSize.height > 0 else { return nil }
        let x = clamp(viewPoint.x, to: viewSize.width) * touchBarSize.width / viewSize.width
        let fromTop = viewSize.height - clamp(viewPoint.y, to: viewSize.height)
        let y = fromTop * touchBarSize.height / viewSize.height
        return CGPoint(x: x, y: y)
    }

    /// `value` limited to the range from 0 to `length`.
    private static func clamp(_ value: CGFloat, to length: CGFloat) -> CGFloat {
        min(max(value, 0), length)
    }
}
