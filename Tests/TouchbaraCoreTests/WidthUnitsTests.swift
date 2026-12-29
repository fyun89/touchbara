import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Width grid units")
struct WidthUnitsTests {
    @Test("one grid unit is 22 points: the 16 point spacer and the 6 point gap after it")
    func gridUnitIsTwentyTwoPoints() {
        // Input: none. Expected: 22. Why: every grid width is a whole number of these units, so an item edge lands on
        // a slat in edit mode.
        #expect(WidthUnits.gridUnit == 22)
    }

    @Test("n units are n x 22 - 6 points, so one unit is the 16 point spacer and three the default button")
    func unitCountsToPoints() {
        // Inputs: 1, 3, 6 and 10 units. Expected: 16, 60, 126 and 214 points. Why: 1 unit is the plain spacer, 3 is the
        // default button and the wide spacer, 6 is the extra wide spacer and 10 is the widest button.
        #expect(WidthUnits.width(units: 1) == 16)
        #expect(WidthUnits.width(units: 3) == 60)
        #expect(WidthUnits.width(units: 6) == 126)
        #expect(WidthUnits.width(units: 10) == 214)
    }

    @Test("each extra unit adds exactly one grid unit of width, so every width stays on the grid")
    func eachUnitAddsOneGridUnit() {
        // Inputs: 1 to 12 units. Expected: each width is one grid unit (22 points) more than the one
        // before it. Why: widths that step in whole grid units keep every item edge on a slat.
        for units in 1...12 {
            let step = WidthUnits.width(units: units + 1) - WidthUnits.width(units: units)
            #expect(step == WidthUnits.gridUnit)
        }
    }
}
