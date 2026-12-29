import CoreGraphics

/// Where the on-screen dot starts and ends for a swipe. The dot starts `lead` points behind the pointer, against the
/// direction of the finger, and travels through the pointer to the same distance ahead of it. So the dot follows
/// the finger: up on a finger moving up, down on a finger moving down, and the same rule sideways.
public enum MiniScreenDotPath {
    /// The start and the end of the dot's travel, or nil when the finger has no direction to follow.
    /// - Parameters:
    ///   - spot: The pointer's screen point. The travel passes through it, at its midpoint.
    ///   - fingerDelta: The finger's movement. Only its direction matters, not its length.
    ///   - lead: The distance from the pointer to each end of the travel, in points.
    public static func points(
        spot: CGPoint, fingerDelta: CGVector, lead: CGFloat
    ) -> (start: CGPoint, end: CGPoint)? {
        let length = (fingerDelta.dx * fingerDelta.dx + fingerDelta.dy * fingerDelta.dy).squareRoot()
        guard length.isFinite, length > 0 else { return nil }
        let unitX = fingerDelta.dx / length
        let unitY = fingerDelta.dy / length
        let start = CGPoint(x: spot.x - unitX * lead, y: spot.y - unitY * lead)
        let end = CGPoint(x: spot.x + unitX * lead, y: spot.y + unitY * lead)
        return (start, end)
    }
}
