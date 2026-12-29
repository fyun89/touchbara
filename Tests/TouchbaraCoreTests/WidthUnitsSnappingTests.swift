import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The unit range of each kind and the snapping of a width onto the 22 pt grid. Every case builds a real
/// kind from a real media key, setting or spacer, and pins widths in points, so what these tests hold is
/// the rule the resize handle ships with.
@Suite("Width unit ranges and snapping")
struct WidthUnitsSnappingTests {
    /// A kind and the units it may take, the range a resize drag may move the item between.
    struct RangeCase: CustomStringConvertible, Sendable {
        /// The kind, built from a real media key, setting or nothing at all.
        let kind: ItemKind
        /// The units the kind allows, narrowest and widest.
        let units: ClosedRange<Int>

        /// The case as text, so a failing expectation names the kind it failed on.
        var description: String { "\(kind) takes \(units)" }
    }

    /// The four kinds and their ranges: a button and a toggle 2 to 10 units, a slider 6 to 20 and a
    /// spacer 1 to 12.
    static let ranges: [RangeCase] = [
        RangeCase(kind: .button(.mediaKey(.playPause)), units: 2...10),
        RangeCase(kind: .toggle(.keepDisplayAwake), units: 2...10),
        RangeCase(kind: .slider(.outputVolume), units: 6...20),
        RangeCase(kind: .spacer, units: 1...12)
    ]

    @Test("each kind offers its own range of units", arguments: WidthUnitsSnappingTests.ranges)
    func eachKindOffersItsOwnRangeOfUnits(_ item: RangeCase) {
        // Input: a play button, the keep-awake toggle, the volume slider and a spacer. Expected: 2...10,
        // 2...10, 6...20 and 1...12 units. Why: the range is the one home of what a drag may offer, so no
        // kind offers a width outside it, and the slider starts at 6 units, 126 pt, near the 120 pt minimum
        // the bar shrinks a slider to.
        #expect(WidthUnits.unitRange(for: item.kind) == item.units)
    }

    /// A kind that always stays fixed, with the width of the units at both ends of its range.
    struct FixedKindCase: CustomStringConvertible, Sendable {
        /// The kind, built from a real media key, setting or nothing at all.
        let kind: ItemKind
        /// The units the kind allows, narrowest and widest.
        let units: ClosedRange<Int>
        /// The fixed width of the narrowest unit.
        let lowWidth: CGFloat
        /// The fixed width of the widest unit.
        let highWidth: CGFloat

        /// The case as text, so a failing expectation names the kind it failed on.
        var description: String { "\(kind) \(units)" }
    }

    /// The three kinds that never become flexible, with the width of their narrowest and widest units. A
    /// width is `units` times 22 pt less the 6 pt gap after it, so 2 units are 38 pt and 10 units 214 pt
    /// for a button and a toggle, and 1 unit is 16 pt and 12 units 258 pt for a spacer.
    static let fixedKinds: [FixedKindCase] = [
        FixedKindCase(kind: .button(.mediaKey(.playPause)), units: 2...10, lowWidth: 38, highWidth: 214),
        FixedKindCase(kind: .toggle(.keepDisplayAwake), units: 2...10, lowWidth: 38, highWidth: 214),
        FixedKindCase(kind: .spacer, units: 1...12, lowWidth: 16, highWidth: 258)
    ]

    @Test(
        "a button, a toggle and a spacer stay fixed at both ends of their range and one unit past each end",
        arguments: WidthUnitsSnappingTests.fixedKinds)
    func fixedKindsStayFixedOneUnitPastEachEnd(_ item: FixedKindCase) {
        // Input: the kind asked for its narrowest unit, one unit less, its widest unit and one unit
        // more, each from its own default width. Expected: the low width at and below the narrow end and
        // the high width at and above the wide end, always `.fixed`. Why: a drag past an end stops at
        // the last unit the kind allows, and only a slider is flexible, so a fixed kind keeps its
        // shape whatever it is asked for.
        let current = item.kind.defaultWidth
        let below = WidthUnits.width(for: item.kind, units: item.units.lowerBound - 1, current: current)
        let atLow = WidthUnits.width(for: item.kind, units: item.units.lowerBound, current: current)
        let atHigh = WidthUnits.width(for: item.kind, units: item.units.upperBound, current: current)
        let above = WidthUnits.width(for: item.kind, units: item.units.upperBound + 1, current: current)
        #expect(below == .fixed(item.lowWidth))
        #expect(atLow == .fixed(item.lowWidth))
        #expect(atHigh == .fixed(item.highWidth))
        #expect(above == .fixed(item.highWidth))
    }

    /// A slider resize: the width the item has now, the units asked for and the width expected.
    struct SliderCase: CustomStringConvertible, Sendable {
        /// The width the item has before the resize, which a hand-edited config may hold.
        let current: ItemWidth
        /// The units the resize asks for, which may be one unit past either end of the range.
        let units: Int
        /// The flexible width the resize must give.
        let expected: ItemWidth

        /// The case as text, so a failing expectation names the case it failed on.
        var description: String { "\(units) units from \(current)" }
    }

    /// The width a config holds for a slider with no width of its own: minimum 120, preferred 240.
    static let defaultSliderWidth: ItemWidth = .flexible(minimum: 120, preferred: 240)

    /// Four slider resizes from that default width: at 6 and 20 units, the ends of the range, and at 5
    /// and 21, one unit past each end. Expected: 126 pt of preferred width at 6 and 5 units and 434 pt
    /// at 20 and 21, each with the 120 pt minimum kept.
    static let sliderEnds: [SliderCase] = [
        SliderCase(current: defaultSliderWidth, units: 5, expected: .flexible(minimum: 120, preferred: 126)),
        SliderCase(current: defaultSliderWidth, units: 6, expected: .flexible(minimum: 120, preferred: 126)),
        SliderCase(current: defaultSliderWidth, units: 20, expected: .flexible(minimum: 120, preferred: 434)),
        SliderCase(current: defaultSliderWidth, units: 21, expected: .flexible(minimum: 120, preferred: 434))
    ]

    @Test(
        "a slider's units land on the grid at both ends of its range and one unit past each end",
        arguments: WidthUnitsSnappingTests.sliderEnds)
    func sliderUnitsLandOnTheGridAtBothEnds(_ item: SliderCase) {
        // Input: the default slider, minimum 120 and preferred 240, asked for 5, 6, 20 and 21 units.
        // Expected: minimum 120 with preferred 126 at 5 and 6, and minimum 120 with preferred 434 at 20
        // and 21. Why: a slider sets `preferred`, not `minimum`, so the new width lands on the grid, and
        // the unit clamps to the 6 to 20 range, which is why 5 and 21 units answer like 6 and 20.
        let kind: ItemKind = .slider(.outputVolume)
        #expect(WidthUnits.width(for: kind, units: item.units, current: item.current) == item.expected)
    }

    /// Four slider resizes from widths the item already has, which decide its minimum: the 120 pt
    /// default, a 200 pt minimum too wide for the new width, a 150 pt minimum that fits and a
    /// hand-edited fixed width.
    static let sliderMinimums: [SliderCase] = [
        SliderCase(
            current: .flexible(minimum: 120, preferred: 240), units: 10,
            expected: .flexible(minimum: 120, preferred: 214)),
        SliderCase(
            current: .flexible(minimum: 200, preferred: 240), units: 6,
            expected: .flexible(minimum: 126, preferred: 126)),
        SliderCase(
            current: .flexible(minimum: 150, preferred: 240), units: 20,
            expected: .flexible(minimum: 150, preferred: 434)),
        SliderCase(current: .fixed(100), units: 8, expected: .flexible(minimum: 120, preferred: 170))
    ]

    @Test(
        "a slider keeps a minimum that fits, lowers one that does not and turns a fixed width flexible",
        arguments: WidthUnitsSnappingTests.sliderMinimums)
    func sliderMinimumNeverGrowsPastItsNewPreferredWidth(_ item: SliderCase) {
        // Input: the default slider at 10 units, a slider with a 200 pt minimum at 6 units, one with a
        // 150 pt minimum at 20 units and a hand-edited .fixed(100) at 8 units. Expected: minimum 120
        // with preferred 214, minimum 126 with preferred 126, minimum 150 with preferred 434 and minimum
        // 120 with preferred 170. Why: the minimum only decides how far a slider shrinks when the bar is
        // full, so it never grows past the width the item now asks for, and a fixed width has no minimum
        // and takes the 120 pt default.
        let kind: ItemKind = .slider(.outputVolume)
        #expect(WidthUnits.width(for: kind, units: item.units, current: item.current) == item.expected)
    }

    @Test("a hand-edited 300 pt button asked for 14 units snaps back to the widest button")
    func aHandEditedButtonSnapsBackToTheWidestButton() {
        // Input: a button whose current width is the hand-edited .fixed(300), asked for 14 units.
        // Expected: .fixed(214), the width of 10 units. Why: 14 units are past the button's 2 to 10
        // range, so the unit clamps to 10 and the off-grid hand-edited width is replaced: a hand-edited
        // width snaps on its next resize.
        let resized = WidthUnits.width(for: .button(.mediaKey(.playPause)), units: 14, current: .fixed(300))
        #expect(resized == .fixed(214))
    }

    /// A width in points and the units it snaps to.
    struct SnapCase: CustomStringConvertible, Sendable {
        /// The width in points, on or off the grid, and possibly not a usable width at all.
        let width: CGFloat
        /// The units the width snaps to.
        let units: Int

        /// The case as text, so a failing expectation names the width it failed on.
        var description: String { "\(width) pt" }
    }

    /// Ten widths and the units each snaps to. Expected: 2, 3, 2, 2, 3, 1, 1, 1, 10 and 3 units.
    static let snaps: [SnapCase] = [
        SnapCase(width: 40, units: 2),
        SnapCase(width: 64, units: 3),
        SnapCase(width: 27, units: 2),
        SnapCase(width: 38, units: 2),
        SnapCase(width: 60, units: 3),
        SnapCase(width: 16, units: 1),
        SnapCase(width: 0, units: 1),
        SnapCase(width: -20, units: 1),
        SnapCase(width: 214, units: 10),
        SnapCase(width: 49, units: 3)
    ]

    @Test(
        "a width snaps to the nearest unit, a halfway width to the unit above it and never below one unit",
        arguments: WidthUnitsSnappingTests.snaps)
    func aWidthSnapsToTheNearestUnit(_ item: SnapCase) {
        // Input: 40, 64, 27, 38, 60, 16, 0, -20, 214 and 49 points. Expected: 2, 3, 2, 2, 3, 1, 1, 1, 10
        // and 3 units. Why: a drag snaps the edge to the slat nearest the width it drew, and 27 pt lies
        // exactly halfway between the 16 pt and 38 pt widths, so it rounds up and a drag right always
        // widens. 49 pt lies exactly halfway between 2 and 3 units, the 38 pt and 60 pt widths, where round
        // half to even would give 2, and a halfway width must give 3, since a drag right always widens.
        // One unit is the narrowest width an item may have, so 0 and a width past the left edge of the
        // screen both answer 1.
        #expect(WidthUnits.units(forWidth: item.width) == item.units)
    }

    /// Widths no grid width can be: far past the cap, both infinities, not a number and the largest
    /// finite CGFloat. Each answers with a unit count instead of trapping on the conversion to Int.
    static let extremes: [SnapCase] = [
        SnapCase(width: 1e19, units: 1000),
        SnapCase(width: .infinity, units: 1000),
        SnapCase(width: -.infinity, units: 1),
        SnapCase(width: .nan, units: 1),
        SnapCase(width: CGFloat.greatestFiniteMagnitude, units: 1000)
    ]

    @Test(
        "a width past the cap, infinite, negative, not a number or the largest finite value never traps",
        arguments: WidthUnitsSnappingTests.extremes)
    func anImpossibleWidthNeverTraps(_ item: SnapCase) {
        // Input: 1e19, positive infinity, negative infinity, not a number and the largest finite
        // CGFloat, in points. Expected: 1000 units, except for the two that are not wide, which answer
        // 1. Why: converting a width this large to Int traps, which would take the bar down mid drag, so
        // the answer stays inside the one to 1000 unit cap.
        #expect(WidthUnits.units(forWidth: item.width) == item.units)
    }

    @Test("the width of 1000 units is 21994 points and one unit more still snaps to the cap")
    func theCapWidthSnapsToTheCap() {
        // Input: the width of 1000 units and the width of 1001 units. Expected: 21994 points for
        // 1000 units, and 1000 units read back from both widths. Why: 1000 units is the widest an item
        // may be, so a width at or past the cap keeps the cap instead of counting units no kind offers.
        #expect(WidthUnits.width(units: 1000) == 21994)
        #expect(WidthUnits.units(forWidth: WidthUnits.width(units: 1000)) == 1000)
        #expect(WidthUnits.units(forWidth: WidthUnits.width(units: 1001)) == 1000)
    }

    @Test("every width of a whole number of units snaps back to that number of units")
    func everyGridWidthSnapsBackToItsUnits() {
        // Input: each of 1 to 50 units, read back as the width those units give. Expected: the same
        // number of units every time. Why: a drag reads the width it wrote on the next move, so a grid
        // width that does not come back unchanged makes the item jump under the pointer while resized.
        for units in 1...50 {
            #expect(WidthUnits.units(forWidth: WidthUnits.width(units: units)) == units, "\(units) units")
        }
    }
}
