import CoreGraphics
import Foundation

/// The coast after a flick: the finger's speed at the lift falls by a fixed factor each frame, and the content moves
/// by the distance that fall covers. The arithmetic is pure. The caller asks for each frame's movement and posts it.
///
/// Movements are in screen points, in the direction the finger moved, the same direction as the touch rule's `dx` and
/// `dy`. The decay time and the stop speed are constants that are not yet checked against a finger on macOS.
public struct MiniScreenCoast: Equatable, Sendable {
    /// The time between two frames of a coast: one frame at 60 Hz.
    public static let tickSeconds: TimeInterval = 1.0 / 60.0
    /// The time constant of the decay: the speed is about 37 percent of its lift speed after this long.
    public static let decaySeconds: TimeInterval = 0.5
    /// The speed, in points a second, below which the coast stops.
    public static let stopSpeed: CGFloat = 30

    /// The speed the coast is at now, in points a second, in the direction of the flick.
    public private(set) var velocity: CGVector

    /// A coast that starts at `velocity`, in points a second.
    public init(velocity: CGVector) {
        self.velocity = velocity
    }

    /// The movement of the next frame in points, or nil once the speed is below `stopSpeed`. A movement that is
    /// returned advances the coast by one frame: the movement is the speed times the decay time times one minus the
    /// decay over one frame, and the speed then falls by that decay. Once nil, every later call is nil too.
    public mutating func nextMovement() -> CGVector? {
        guard velocity.speed >= Self.stopSpeed else { return nil }
        let decay = exp(-Self.tickSeconds / Self.decaySeconds)
        let distance = CGFloat(Self.decaySeconds * (1 - decay))
        let movement = CGVector(dx: velocity.dx * distance, dy: velocity.dy * distance)
        velocity = CGVector(dx: velocity.dx * CGFloat(decay), dy: velocity.dy * CGFloat(decay))
        return movement
    }
}

extension CGVector {
    /// The length of the vector. For a velocity in points a second, this is its speed.
    var speed: CGFloat {
        (dx * dx + dy * dy).squareRoot()
    }
}
