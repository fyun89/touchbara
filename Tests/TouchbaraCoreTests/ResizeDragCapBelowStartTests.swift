import CoreGraphics
import Testing

@testable import TouchbaraCore

/// When the bar's cap is below the units an item already holds, a drag or a press never shrinks
/// it. `ResizeDrag.step` cuts at the higher of the cap and the start, so a press keeps the units the item
/// holds, a drag to the right keeps them and reports the bar full, and a drag to the left still narrows
/// by its own units. The cases that shrink an item below its units are red until that cut is made;
/// the narrowing case is a pin that stays green.
@Suite("A resize drag never shrinks an item the bar cannot hold")
struct ResizeDragCapBelowStartTests {
    /// The units a button takes, which every case below drags within.
    static let buttons: ClosedRange<Int> = 2...10

    @Test("a press keeps the units of an item the bar cannot hold, even at a cap of one unit")
    func aPressKeepsTheUnitsOfAnItemTheBarCannotHold() {
        // Input: a hand-set 30 point button, which reads back as 2 units, pressed without a movement, and pressed
        // with a movement that is not a number, on the 2 to 10 range with a bar whose cap is 1 unit. Expected: 2
        // units and no bar-full flag both times. Why: a press that moves nothing leaves the width alone, and a cap
        // below the units the item holds is no reason to shrink it to 1 unit, 16 points, on a press.
        let still = ResizeDrag.step(startUnits: 2, dx: 0, range: Self.buttons, maxUnits: 1)
        let unreadable = ResizeDrag.step(startUnits: 2, dx: .nan, range: Self.buttons, maxUnits: 1)
        #expect(still == ResizeDrag.Step(units: 2, hitLimit: false), "a press with no movement")
        #expect(unreadable == ResizeDrag.Step(units: 2, hitLimit: false), "a movement that is not a number")
    }

    @Test("a drag to the right keeps the units of an item the bar cannot hold and reports the bar full")
    func aDragToTheRightKeepsTheUnitsAndReportsTheBarFull() {
        // Input: an item of 4 units, the 75 point button that reads back as 4 units, on the 2 to 10 range with a bar
        // whose cap is 3 units. It is dragged one grid unit to the right, 500 points to the right and an infinite
        // distance to the right. Expected: 4 units with the bar-full flag each time. Why: the drag asks for a width the
        // bar has no room for, so the bar-full note shows, as it does for any drag that grows past the bar, and the
        // item keeps the units it holds instead of dropping to the cap.
        let oneUnit = ResizeDrag.step(
            startUnits: 4, dx: WidthUnits.gridUnit, range: Self.buttons, maxUnits: 3)
        let far = ResizeDrag.step(startUnits: 4, dx: 500, range: Self.buttons, maxUnits: 3)
        let infinite = ResizeDrag.step(startUnits: 4, dx: .infinity, range: Self.buttons, maxUnits: 3)
        #expect(oneUnit == ResizeDrag.Step(units: 4, hitLimit: true), "one grid unit to the right")
        #expect(far == ResizeDrag.Step(units: 4, hitLimit: true), "500 points to the right")
        #expect(infinite == ResizeDrag.Step(units: 4, hitLimit: true), "an infinite movement to the right")
    }

    @Test("a drag to the left narrows an item the bar cannot hold by its own units, not down to the cap")
    func aDragToTheLeftNarrowsByItsOwnUnits() {
        // Input: an item of 5 units dragged one grid unit to the left, on the 2 to 10 range with a
        // bar whose cap is 3 units. Expected: 4 units and no bar-full flag. Why: a cap below the units
        // the item holds must not pull a narrowing drag further down than the units the drag asks for,
        // and a drag that narrows is never a full bar.
        let step = ResizeDrag.step(startUnits: 5, dx: -WidthUnits.gridUnit, range: Self.buttons, maxUnits: 3)
        #expect(step == ResizeDrag.Step(units: 4, hitLimit: false))
    }

    @Test("a drag to the left still narrows an item the bar cannot hold down to the range's low end")
    func aDragToTheLeftStillNarrowsToTheRange() {
        // Input: an item of 4 units, dragged one grid unit to the left and then 500 points to the left,
        // on the 2 to 10 range with a bar whose cap is 3 units. Expected: 3 units, then 2 units, and
        // neither with the bar-full flag. Why: the cut stops the cap from shrinking an item, but the
        // user's own narrowing still works, down to the range's low end.
        let one = ResizeDrag.step(startUnits: 4, dx: -WidthUnits.gridUnit, range: Self.buttons, maxUnits: 3)
        let far = ResizeDrag.step(startUnits: 4, dx: -500, range: Self.buttons, maxUnits: 3)
        #expect(one == ResizeDrag.Step(units: 3, hitLimit: false))
        #expect(far == ResizeDrag.Step(units: 2, hitLimit: false))
    }

    @Test("a press keeps the widest units a width reads back as, whatever the cap")
    func aPressKeepsTheWidestUnitsWhateverTheCap() {
        // Input: an item of 1000 units, the most `WidthUnits.units(forWidth:)` answers, pressed without a movement, on
        // the 2 to 10 range with a bar whose cap is 6 units. Expected: 1000 units and no bar-full flag. Why: a cap is
        // never an answer below the units an item holds, at any size the item can hold.
        let step = ResizeDrag.step(startUnits: 1000, dx: 0, range: Self.buttons, maxUnits: 6)
        #expect(step == ResizeDrag.Step(units: 1000, hitLimit: false))
    }

    @Test("for every start and every cap, a press or a drag to the right never narrows the item")
    func noCapNarrowsAPressOrADragToTheRight() {
        // Input: each start of 1, 2, 4, 10, 14 and 1000 units against each cap of 1, 3, 6 and 12 units,
        // with movements of -500, -22, 0, 22 and 500 points, on the 2 to 10 range. Expected: a press or
        // a drag to the right answers at least the start, a drag to the left answers at most the start,
        // no answer is above the higher of the cap and the start, and the bar-full flag is set only when
        // the answer sits at that higher value, never on a press. Why: this is the no-shrink guarantee,
        // checked where the cap sits below, inside and above the item's units and at both ends of the range.
        let movements: [CGFloat] = [-500, -22, 0, 22, 500]
        for start in [1, 2, 4, 10, 14, 1000] {
            for cap in [1, 3, 6, 12] {
                for movement in movements {
                    let step = ResizeDrag.step(
                        startUnits: start, dx: movement, range: Self.buttons, maxUnits: cap)
                    let context = "start \(start), cap \(cap), \(movement) pt"
                    if movement >= 0 {
                        #expect(step.units >= start, "\(context)")
                    }
                    if movement <= 0 {
                        #expect(step.units <= start, "\(context)")
                    }
                    #expect(step.units <= max(cap, start), "\(context)")
                    if step.hitLimit {
                        #expect(step.units == max(cap, start), "\(context)")
                    }
                    if movement == 0 {
                        #expect(step.hitLimit == false, "\(context)")
                    }
                }
            }
        }
    }
}
