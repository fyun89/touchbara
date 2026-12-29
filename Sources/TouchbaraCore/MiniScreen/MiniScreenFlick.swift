import CoreGraphics
import Foundation

/// One reported position of the finger, and the time it arrived. In time order, these are the trail of a swipe.
public struct MiniScreenFlickSample: Equatable, Sendable {
    public let position: CGPoint
    public let time: TimeInterval

    public init(position: CGPoint, time: TimeInterval) {
        self.position = position
        self.time = time
    }
}

/// How fast the finger was moving when it lifted, and whether that speed is a flick that coasts. Pure: the caller
/// passes the trail, in time order, and the time of the lift.
public enum MiniScreenFlick {
    /// The last part of the trail before a lift that sets its speed, in seconds.
    public static let measuredSeconds: TimeInterval = 0.1
    /// The shortest span, in seconds, that a speed is measured over: one frame at 60 Hz. Samples that span less than
    /// this came in one burst, as they do after a stall, and their gap says nothing about how fast the finger moved.
    public static let minimumSpanSeconds: TimeInterval = 1.0 / 60.0
    /// The speed, in points a second, at which a lift coasts.
    public static let minimumSpeed: CGFloat = 200
    /// The fastest speed, in points a second, that a lift can carry. A faster reading is cut to this speed, in its
    /// own direction. At this speed a coast covers about 2000 points.
    public static let maximumSpeed: CGFloat = 4000

    /// The velocity, in points a second, from the first sample to the last of those that arrive in the
    /// `measuredSeconds` up to `lift`. It is zero when fewer than two samples fall in that part, or when they span
    /// less than `minimumSpanSeconds`. A speed above `maximumSpeed` is cut to it, in the same direction.
    public static func velocity(of samples: [MiniScreenFlickSample], endingAt lift: TimeInterval) -> CGVector
    {
        let window = samples.filter { $0.time >= lift - measuredSeconds && $0.time <= lift }
        guard let first = window.first, let last = window.last else { return .zero }
        let span = last.time - first.time
        guard span >= minimumSpanSeconds else { return .zero }
        let average = CGVector(
            dx: (last.position.x - first.position.x) / span,
            dy: (last.position.y - first.position.y) / span)
        return capped(average)
    }

    /// The velocity cut to `maximumSpeed`, in its own direction. A velocity at or under the maximum is unchanged.
    private static func capped(_ velocity: CGVector) -> CGVector {
        let speed = velocity.speed
        guard speed > maximumSpeed else { return velocity }
        let scale = maximumSpeed / speed
        return CGVector(dx: velocity.dx * scale, dy: velocity.dy * scale)
    }

    /// Whether a lift at `velocity` coasts. Its full speed counts, so a diagonal flick is judged by its speed.
    public static func startsCoast(_ velocity: CGVector) -> Bool {
        velocity.speed >= minimumSpeed
    }
}
