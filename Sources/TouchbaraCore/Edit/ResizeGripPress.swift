import CoreGraphics

/// When a press on the resize grip of a bar item becomes a resize: once the pointer has moved the threshold from
/// where the press began. A press that moves less does nothing. Pure, so the threshold is tested
/// without the app.
public enum ResizeGripPress {
    /// True when the pointer, moved from `start` to `point`, has gone at least `threshold` points in a straight line.
    /// The reach counts in every direction and is inclusive at its edge, the same reach that starts a drag of an item,
    /// so a press that wobbles less than the threshold stays a press. A position that is not a number never reaches
    /// it, so a stray pointer value starts nothing.
    ///
    /// - Parameters:
    ///   - start: where the press began, in the same coordinates as `point`.
    ///   - point: where the pointer is now.
    ///   - threshold: the reach, in points, that a press must cover before it becomes a resize.
    /// - Returns: true when the press has covered the reach.
    public static func startsResize(from start: CGPoint, to point: CGPoint, threshold: CGFloat) -> Bool {
        let movedX = point.x - start.x
        let movedY = point.y - start.y
        return movedX * movedX + movedY * movedY >= threshold * threshold
    }

    /// How far a resize drag has moved sideways from where its press began, in the points the two positions
    /// are in: positive to the right, negative to the left, and zero for a move that is only up or down.
    /// The grip passes the bar's layer points, which are the drawn-bar points the layout works in, so
    /// the answer feeds `ResizeDrag` in the grid's own points. A position that is not a number gives a
    /// movement that is not a number, which a drag does not count.
    ///
    /// - Parameters:
    ///   - start: where the press began.
    ///   - point: where the pointer is now, in the same points as `start`.
    /// - Returns: the sideways movement from `start` to `point`.
    public static func horizontalMovement(from start: CGPoint, to point: CGPoint) -> CGFloat {
        point.x - start.x
    }
}
