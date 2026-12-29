import CoreGraphics

/// The on-screen dot's path for one swipe. The dot starts `lead` points behind the pointer, against the finger's first
/// direction of movement, and runs through the pointer to the same distance ahead. `centre(travelled:)` gives the
/// dot's centre for the finger's total travel so far, and holds it at either end of the path.
public struct MiniScreenDotTravel: Equatable, Sendable {
    /// Where the dot starts, at a travel of zero.
    public let start: CGPoint
    /// The unit direction from the start toward the far end.
    private let direction: CGVector
    /// The distance from the start to the far end: twice the lead.
    private let length: CGFloat

    /// The path for a swipe at `spot` whose first finger movement is `fingerDelta`. Nil when the spot is not a finite
    /// point, when the lead is not above zero, or when the movement has no direction.
    public init?(spot: CGPoint, fingerDelta: CGVector, lead: CGFloat) {
        guard spot.x.isFinite, spot.y.isFinite, lead > 0 else { return nil }
        guard let points = MiniScreenDotPath.points(spot: spot, fingerDelta: fingerDelta, lead: lead) else {
            return nil
        }
        start = points.start
        length = 2 * lead
        direction = CGVector(
            dx: (points.end.x - points.start.x) / length, dy: (points.end.y - points.start.y) / length)
    }

    /// The dot's centre after the finger has travelled `travelled` since the swipe began, held at either end of the
    /// path. Nil when the travel is not finite, so the dot is never placed at a point that does not exist.
    public func centre(travelled: CGVector) -> CGPoint? {
        guard travelled.dx.isFinite, travelled.dy.isFinite else { return nil }
        let along = travelled.dx * direction.dx + travelled.dy * direction.dy
        let distance = min(max(along, 0), length)
        return CGPoint(x: start.x + direction.dx * distance, y: start.y + direction.dy * distance)
    }
}
