import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The arithmetic of a resize drag: how far the pointer moved in points becomes how many grid units
/// the item resizes to, cut by the range of the kind and by the widest width the bar has room for. These
/// tests pin the rounding to a unit of 22 points, both cuts, the bar-full flag that only the bar's cut
/// sets, and the movements that must not trap on the way to an Int.
@Suite("The units a resize drag answers")
struct ResizeDragTests {
    /// A movement in points and the units the drag answers for it.
    struct RoundingCase: Sendable {
        /// How far the pointer moved, in points, positive to the right.
        let dx: CGFloat
        /// The units the drag answers.
        let units: Int
    }

    /// Five movements around one unit of 22 points, each from 4 units: 10, 11 and 12 points to the right,
    /// and 11 and 12 points to the left.
    static let roundings: [RoundingCase] = [
        RoundingCase(dx: 10, units: 4),
        RoundingCase(dx: 11, units: 5),
        RoundingCase(dx: 12, units: 5),
        RoundingCase(dx: -11, units: 3),
        RoundingCase(dx: -12, units: 3)
    ]

    @Test(
        "a drag rounds to the nearest unit, and a drag of exactly half a unit rounds away from zero",
        arguments: ResizeDragTests.roundings)
    func aDragRoundsToTheNearestUnit(_ item: RoundingCase) {
        // Input: a movement of 10, 11 or 12 points right of 4 units, and of 11 or 12 points left of them, on
        // the 2 to 10 unit range of a button with a bar that holds all 10 units. Expected: 4, 5, 5, 3 and 3
        // units, each with no bar-full flag. Why: 22 points are one unit, so 10 points, which is 0.45 of a unit,
        // moves nothing and 12 points move one unit, while 11 points, exactly half a unit, also move one unit
        // since half rounds away from zero. That is what keeps a drag to the right always widening.
        let step = ResizeDrag.step(startUnits: 4, dx: item.dx, range: 2...10, maxUnits: 10)
        #expect(step == ResizeDrag.Step(units: item.units, hitLimit: false), "\(item.dx) pt of movement")
    }

    @Test("a drag of a whole grid unit moves exactly one unit, so the new edge stays on the grid")
    func aDragOfAWholeGridUnitMovesOneUnit() {
        // Input: drags of one grid unit right, three grid units right and one grid unit left, from 4 units on
        // the 2 to 10 range with a bar that holds 10. Expected: 5, 7 and 3 units, each with no bar-full flag.
        // Why: the drag counts its movement in grid units, so a movement of N units answers N units and the
        // resized edge lands on a grid slat instead of between two of them.
        let right = ResizeDrag.step(startUnits: 4, dx: WidthUnits.gridUnit, range: 2...10, maxUnits: 10)
        let wide = ResizeDrag.step(startUnits: 4, dx: 3 * WidthUnits.gridUnit, range: 2...10, maxUnits: 10)
        let left = ResizeDrag.step(startUnits: 4, dx: -WidthUnits.gridUnit, range: 2...10, maxUnits: 10)
        #expect(right == ResizeDrag.Step(units: 5, hitLimit: false))
        #expect(wide == ResizeDrag.Step(units: 7, hitLimit: false))
        #expect(left == ResizeDrag.Step(units: 3, hitLimit: false))
    }

    /// Where a drag stopped: the units it started from, the movement in points, the range of the kind, the
    /// widest units the bar holds, and the units and the bar-full flag the drag must answer.
    struct CutCase: CustomStringConvertible, Sendable {
        /// Which cut the case is about, so a failing expectation names it.
        let label: String
        /// The units the item holds when the drag starts.
        let startUnits: Int
        /// How far the pointer moved, in points, positive to the right.
        let dx: CGFloat
        /// The units the kind allows.
        let range: ClosedRange<Int>
        /// The widest units the bar has room for, which is what `EditSession.maxUnits(for:)` answers.
        let maxUnits: Int
        /// The units the drag answers.
        let units: Int
        /// Whether the bar cut the answer, the only cut that answers true.
        let hitLimit: Bool

        /// The case as text, so a failing expectation names the cut it failed on.
        var description: String { label }
    }

    /// Five cuts, each from 4 units on the 2 to 10 range of a button: a drag past the low end of the range,
    /// one past the high end with room to spare in the bar, one the bar cuts, one that lands exactly on the
    /// units of the bar and one both cuts.
    static let cuts: [CutCase] = [
        CutCase(
            label: "past the low end of the range", startUnits: 4, dx: -500, range: 2...10, maxUnits: 10,
            units: 2, hitLimit: false),
        CutCase(
            label: "past the high end of the range", startUnits: 4, dx: 500, range: 2...10, maxUnits: 12,
            units: 10, hitLimit: false),
        CutCase(
            label: "cut by the bar", startUnits: 4, dx: 4 * WidthUnits.gridUnit, range: 2...10, maxUnits: 6,
            units: 6, hitLimit: true),
        CutCase(
            label: "exactly at the units of the bar", startUnits: 4, dx: 2 * WidthUnits.gridUnit,
            range: 2...10, maxUnits: 6, units: 6, hitLimit: false),
        CutCase(
            label: "cut by the range and by the bar", startUnits: 4, dx: 500, range: 2...10, maxUnits: 6,
            units: 6, hitLimit: true)
    ]

    @Test(
        "a drag stops at the range and at the widest the bar holds, and only the bar reports the bar full",
        arguments: ResizeDragTests.cuts)
    func aDragStopsAtTheRangeAndAtTheBar(_ item: CutCase) {
        // Input: a drag of 500 points left of 4 units, one of 500 points right with a bar that holds 12 units,
        // one of 4 grid units, 88 points, with a bar that holds 6, one of 2 grid units, 44 points, with that bar,
        // and one of 500 points right with that bar. Expected: 2, 10, 6, 6 and 6 units, and only the last three
        // report the bar full. Why: `EditSession.maxUnits(for:)` never answers fewer units than the item holds, so
        // reaching the range's own end is not the bar being full, while an answer the range clamped above `maxUnits`
        // is cut by the bar and the app then shows its bar-full note.
        let step = ResizeDrag.step(
            startUnits: item.startUnits, dx: item.dx, range: item.range, maxUnits: item.maxUnits)
        #expect(step == ResizeDrag.Step(units: item.units, hitLimit: item.hitLimit), "\(item.description)")
    }

    @Test("a press with no movement answers the units the item holds and never reports the bar full")
    func aPressWithNoMovementAnswersTheUnitsTheItemHolds() {
        // Input: no movement at all, from 4 units on the 2 to 10 range with a bar that holds 10. Expected: 4
        // units and no bar-full flag. Why: a press that does not move leaves the width alone, which is also what
        // keeps a press under the drag threshold from changing a width at all.
        let step = ResizeDrag.step(startUnits: 4, dx: 0, range: 2...10, maxUnits: 10)
        #expect(step == ResizeDrag.Step(units: 4, hitLimit: false))
    }

    @Test(
        "only a drag that would grow past the units of the bar reports the bar full, so shrinking never does")
    func shrinkingNeverReportsTheBarFull() {
        // Input: an item the bar already holds at 4 units, so maxUnits is 4 as well, dragged one unit left, far
        // past the low end of the range and one unit right. Expected: 3 units, 2 units and 4 units, and only the
        // drag to the right reports the bar full. Why: `EditSession.maxUnits(for:)` never answers fewer units
        // than the item holds, so only a movement that grows past it is cut by the bar. A drag that narrows is
        // never cut, which is why the bar-full note never shows while an item shrinks.
        let narrow = ResizeDrag.step(startUnits: 4, dx: -WidthUnits.gridUnit, range: 2...10, maxUnits: 4)
        let far = ResizeDrag.step(startUnits: 4, dx: -500, range: 2...10, maxUnits: 4)
        let wide = ResizeDrag.step(startUnits: 4, dx: WidthUnits.gridUnit, range: 2...10, maxUnits: 4)
        #expect(narrow == ResizeDrag.Step(units: 3, hitLimit: false))
        #expect(far == ResizeDrag.Step(units: 2, hitLimit: false))
        #expect(wide == ResizeDrag.Step(units: 4, hitLimit: true))
    }

    /// A movement that is not a width on the grid, and what it answers: the units and the bar-full flag.
    struct ExtremeCase: CustomStringConvertible, Sendable {
        /// How far the pointer moved, in points: huge, infinite, or not a number at all.
        let dx: CGFloat
        /// The units the drag answers.
        let units: Int
        /// Whether the bar cut the answer.
        let hitLimit: Bool

        /// The case as text, so a failing expectation names the movement it failed on.
        var description: String { "\(dx) pt" }
    }

    /// Five movements no width on the grid can be, each from 4 units on the 2 to 10 range with a bar that holds
    /// 6 units, so both cuts are in play: the bar cuts a drag to the right and the range cuts one to the left.
    static let extremes: [ExtremeCase] = [
        ExtremeCase(dx: 1e19, units: 6, hitLimit: true),
        ExtremeCase(dx: -1e19, units: 2, hitLimit: false),
        ExtremeCase(dx: .infinity, units: 6, hitLimit: true),
        ExtremeCase(dx: -.infinity, units: 2, hitLimit: false),
        ExtremeCase(dx: .nan, units: 4, hitLimit: false)
    ]

    @Test(
        "a drag past any number, an infinite one or not a number answers an end of the range and never traps",
        arguments: ResizeDragTests.extremes)
    func anImpossibleDragNeverTraps(_ item: ExtremeCase) {
        // Input: movements of 1e19 points, of the same amount to the left, of both infinities and of not a
        // number, from 4 units on the 2 to 10 range with a bar that holds 6 units. Expected: 6 units with the
        // bar full for the two to the right, 2 units without the bar full for the two to the left, and 4 units,
        // the units the item holds, for not a number. Why: turning an infinite or a huge movement into an Int
        // traps, which would take the bar down mid drag, so every number answers a step, and a movement that is
        // not a number counts as no movement at all, since there is no width to move to.
        let step = ResizeDrag.step(startUnits: 4, dx: item.dx, range: 2...10, maxUnits: 6)
        #expect(step == ResizeDrag.Step(units: item.units, hitLimit: item.hitLimit), "\(item.description)")
    }

    /// A kind, the units it holds when the drag starts, and the units a drag to each end of its own range
    /// answers.
    struct KindCase: CustomStringConvertible, Sendable {
        /// The kind whose range the drag moves between.
        let kind: ItemKind
        /// The units the item holds when the drag starts, one of the units of the range.
        let startUnits: Int
        /// The units a drag far to the right answers, the widest unit of the range.
        let widest: Int
        /// The units a drag far to the left answers, the narrowest unit of the range.
        let narrowest: Int

        /// The case as text, so a failing expectation names the kind it failed on.
        var description: String { "\(kind)" }
    }

    /// A slider and a spacer, whose ranges differ from the 2 to 10 units of a button at both ends.
    static let kinds: [KindCase] = [
        KindCase(kind: .slider(.outputVolume), startUnits: 12, widest: 20, narrowest: 6),
        KindCase(kind: .spacer, startUnits: 6, widest: 12, narrowest: 1)
    ]

    @Test(
        "the range decides where a drag stops, so a slider stops at 20 units and a spacer at 12",
        arguments: ResizeDragTests.kinds)
    func theRangeDecidesWhereADragStops(_ item: KindCase) {
        // Input: a drag of 500 points right and of 500 points left from a unit inside the kind's own range, with
        // a bar that holds the widest unit of that range. Expected: the widest and the narrowest units of that
        // range, each with no bar-full flag. Why: the range is a parameter of the step, answered by
        // `WidthUnits.unitRange(for:)`, and not a number the step owns, so each kind stops where its own units
        // stop and no kind offers a width outside its own range.
        let range = WidthUnits.unitRange(for: item.kind)
        let wide = ResizeDrag.step(
            startUnits: item.startUnits, dx: 500, range: range, maxUnits: range.upperBound)
        let narrow = ResizeDrag.step(
            startUnits: item.startUnits, dx: -500, range: range, maxUnits: range.upperBound)
        #expect(wide == ResizeDrag.Step(units: item.widest, hitLimit: false), "a drag right on \(item)")
        #expect(narrow == ResizeDrag.Step(units: item.narrowest, hitLimit: false), "a drag left on \(item)")
    }

    @Test("a start above the range never moves further out on a drag to the right")
    func aStartAboveTheRangeNeverMovesFurtherOutOnADragToTheRight() {
        // Input: an item of 14 units, above the 2 to 10 range of a button, dragged 30 points to the right, with a
        // bar that holds 14 units. Expected: 14 units and no bar-full flag. Why: a drag to the right never answers
        // fewer units than the item holds, and the clamp window takes in the start, so a drag that only widens the
        // item leaves an item that started above the range where it is, instead of pulling it down to the
        // range's end.
        let step = ResizeDrag.step(startUnits: 14, dx: 30, range: 2...10, maxUnits: 14)
        #expect(step == ResizeDrag.Step(units: 14, hitLimit: false))
    }

    @Test("a start below the range never moves further out on a drag to the left")
    func aStartBelowTheRangeNeverMovesFurtherOutOnADragToTheLeft() {
        // Input: an item of 1 unit, below the 2 to 10 range of a button, dragged 30 points to the left, with a
        // bar that holds 10 units. Expected: 1 unit and no bar-full flag. Why: a drag to the left never answers
        // more units than the item holds, and the clamp window takes in the start, so the range does not lift an
        // item that started below it up to the range's low end on a drag that only narrows it.
        let step = ResizeDrag.step(startUnits: 1, dx: -30, range: 2...10, maxUnits: 10)
        #expect(step == ResizeDrag.Step(units: 1, hitLimit: false))
    }

    @Test("a press with no movement below the range does not report a full bar")
    func aPressBelowTheRangeWithNoMovementIsNotReportedAsAFullBar() {
        // Input: an item of 1 unit, below the 2 to 10 range, pressed without any movement, with a bar that holds
        // 1 unit. Expected: 1 unit and no bar-full flag. Why: a press that moves nothing leaves the width alone,
        // and the range pulling toward its own low end is not the bar being cut, so the bar-full note never shows
        // for a press that changes nothing.
        let step = ResizeDrag.step(startUnits: 1, dx: 0, range: 2...10, maxUnits: 1)
        #expect(step == ResizeDrag.Step(units: 1, hitLimit: false))
    }

    @Test("a drag to the right from below the range still reports a full bar when the bar cannot grow")
    func aDragToTheRightFromBelowTheRangeStillReportsAFullBar() {
        // Input: an item of 1 unit, below the 2 to 10 range, dragged one grid unit to the right, with a bar that
        // holds 1 unit. Expected: 1 unit and the bar-full flag. Why: the item asks to grow to 2 units, which the
        // bar cannot hold, so the cut is the bar's own and the bar-full note still shows.
        let step = ResizeDrag.step(startUnits: 1, dx: WidthUnits.gridUnit, range: 2...10, maxUnits: 1)
        #expect(step == ResizeDrag.Step(units: 1, hitLimit: true))
    }
}
