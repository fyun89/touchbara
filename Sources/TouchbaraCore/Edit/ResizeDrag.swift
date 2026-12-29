import CoreGraphics

/// The arithmetic of a resize drag: how far the pointer moved in points becomes how many grid units the item
/// resizes to. Pure, and it never traps: a movement that is not a number, an infinite one or a huge one answers a
/// step like any other, which keeps a stray pointer value from taking the bar down mid drag.
public enum ResizeDrag {
    /// One answer of a drag: the units the item resizes to, and whether the bar cut that answer.
    public struct Step: Equatable, Sendable {
        /// The units the item resizes to: inside the kind's range, widened to take in the start, and no wider than
        /// the bar has room for. A bar with less room than the item already holds does not shrink it, so the answer
        /// then keeps the units the item starts with.
        public let units: Int
        /// True when the drag asked for more units than the answer and the bar cut them. The bar cuts at the wider of
        /// its room and the units the item starts with, and only that cut sets the flag: only a cut by the bar means
        /// the item wanted a width the bar has no room for, which is what the app shows its bar-full note for. An
        /// answer stopped by the kind's own range is the kind's own end, not a full bar, so the flag stays
        /// false, and a press asks for no more units, so it never sets the flag.
        public let hitLimit: Bool

        /// Creates an answer of a drag.
        ///
        /// - Parameters:
        ///   - units: the units the item resizes to.
        ///   - hitLimit: whether the bar cut those units.
        public init(units: Int, hitLimit: Bool) {
            self.units = units
            self.hitLimit = hitLimit
        }
    }

    /// How far one movement may reach in units before it is capped, so the turn into an Int cannot trap. A movement
    /// of a million units is far wider than any bar, so the cap never changes an answer a hand could reach.
    private static let movementWindow: CGFloat = 1_000_000

    /// The units `startUnits` becomes after a drag of `dx` points, cut by the units the kind allows and by the
    /// widest units the bar has room for.
    ///
    /// A drag counts its movement in grid units: `dx` points are turned into units by dividing by
    /// `WidthUnits.gridUnit` and rounding to the nearest one, halves away from zero, so a drag of a whole unit
    /// moves a whole unit and the new edge lands on a grid slat. The units that gives are added to `startUnits`,
    /// clamped into `range`, which is where the kind stops, and then cut where the bar stops. The bar's cut is
    /// `maxUnits`, or `startUnits` when the bar has room for fewer units than the item already holds, so a bar with
    /// less room never shrinks an item: a press keeps the units it holds, a drag to the right keeps at least them, and
    /// a drag to the left still narrows by its own units. A start outside `range` keeps its own side of it: the clamp
    /// window is `range` widened to take in `startUnits`, so no drag moves the item further out than it started.
    /// Only a drag that asks for more units than that cut answers `hitLimit`, since only that cut means the item
    /// wanted a width the bar has no room for. A drag that stops at the kind's own end, while the bar holds that
    /// end, is not a full bar, and neither is a drag that does not grow the item, nor a press.
    ///
    /// - Parameters:
    ///   - startUnits: the units the item holds when the drag starts.
    ///   - dx: how far the pointer moved in points, positive to the right. A movement that is not a number counts
    ///     as no movement at all, since there is no width to move to, and an infinite or huge one answers an end of
    ///     the range instead of trapping on the way to an Int.
    ///   - range: the units the kind allows, the range a resize drag moves the item between.
    ///   - maxUnits: the widest units the bar has room for, which `EditSession.maxUnits(for:)` answers.
    /// - Returns: the units to resize to and whether the bar cut them.
    public static func step(startUnits: Int, dx: CGFloat, range: ClosedRange<Int>, maxUnits: Int) -> Step {
        let moved = movedUnits(dx)
        let sum = startUnits.addingReportingOverflow(moved)
        let raw = sum.overflow ? (moved < 0 ? Int.min : Int.max) : sum.partialValue
        let low = min(range.lowerBound, startUnits)
        let high = max(range.upperBound, startUnits)
        let clamped = min(max(raw, low), high)
        let cut = max(maxUnits, startUnits)
        return Step(units: min(clamped, cut), hitLimit: clamped > cut)
    }

    /// The units a movement of `dx` points answers: its length counted in grid units and rounded to the nearest one,
    /// halves away from zero, so that 11 points, exactly half of a 22 point unit, move one unit. A movement that is
    /// not a number answers no movement, and one that is infinite or too large to count is capped at the movement
    /// window before it becomes an Int, which is the only reason the turn cannot trap.
    ///
    /// - Parameters:
    ///   - dx: how far the pointer moved in points, positive to the right.
    private static func movedUnits(_ dx: CGFloat) -> Int {
        guard !dx.isNaN else { return 0 }
        let moved = WidthUnits.gridUnits(for: dx)
        let capped = min(max(moved, -movementWindow), movementWindow)
        return Int(capped)
    }
}
