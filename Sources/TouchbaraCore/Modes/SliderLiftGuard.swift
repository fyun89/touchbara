/// The lift of a slider that a view change let go. When a view change lets a held slider go as no press, the finger
/// is still down, and its later lift would reach the slider release and count a press that no slider pause holds.
/// Under a one-click policy that press sends a kept temporary view back to main. The guard swallows that one lift,
/// so the lift only ends the drag. A new press on a slider is a press of its own and ends an earlier swallow.
///
/// Pure: the caller reports each event, and the guard answers whether a lift counts as a press. It reads no clock
/// and holds no timer, so it answers the same in a test as on screen.
public struct SliderLiftGuard: Equatable, Sendable {
    /// Whether the next lift of a slider is swallowed, since a view change let go of the slider under the finger.
    public private(set) var swallowsNextLift = false

    /// Builds a guard with nothing to swallow.
    public init() {}

    /// A view change happened. When `sliderWasHeld` is true it let go of a held slider, so the lift still to come
    /// counts as no press. A view change with no held slider changes nothing, and it keeps a swallow still to come,
    /// since the finger on the slider is still down.
    public mutating func viewChanged(sliderWasHeld: Bool) {
        if sliderWasHeld {
            swallowsNextLift = true
        }
    }

    /// A finger went down on a slider: a press of its own, which ends any swallow an earlier view change left.
    public mutating func sliderPressed() {
        swallowsNextLift = false
    }

    /// A finger left a slider. Answers whether the lift counts as a press, and ends the swallow either way.
    public mutating func sliderLifted() -> Bool {
        let counts = !swallowsNextLift
        swallowsNextLift = false
        return counts
    }
}
