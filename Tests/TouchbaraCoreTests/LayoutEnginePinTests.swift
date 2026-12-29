import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The placement `index` has in `result`, or nil when no placement has it. A test names
/// a placement by the index the layout gives it, so it does not depend on the order the
/// placements are held in.
///
/// - Parameter index: the placement index to look for.
private func placement(_ result: LayoutResult, at index: Int) -> Placement? {
    result.placements.first { $0.index == index }
}

/// A spacer that shrinks and grows between `minimum` and `preferred`, the way
/// `LayoutEngineTests.flexible` builds one. A layout test keeps its own copy of the
/// helper instead of reaching into another test type.
///
/// - Parameters:
///   - id: the item id.
///   - minimum: the narrowest the item may become before it is dropped.
///   - preferred: the width the item asks for when there is room.
private func flexibleItem(_ id: String, minimum: CGFloat, preferred: CGFloat) -> BarItem {
    BarItem(id: id, kind: .spacer, width: .flexible(minimum: minimum, preferred: preferred))
}

/// The bar gets a pin button at the right end, directly left of the group switch, with
/// one gap between them. Together they are the right-end block, `[pin][gap][switch]`,
/// and the block is never dropped, like the switch today. The pin's placement index is
/// `items.count + 1` while the switch keeps `items.count`, so the pin keeps its index
/// whatever items are dropped. A `pinWidth` of nil means no pin at all, and then every
/// result is the one the layout gives without that argument.
@Suite("The layout with a pin")
struct LayoutEnginePinTests {
    /// Input: none. Expected: `ItemDefaults.pinWidth` is 38 points and equals
    /// `WidthUnits.width(units: 2)`. Arithmetic: a grid unit is the 16 point spacer
    /// plus the 6 point gap, 22 points, so 2 units are 2 * 22 - 6 = 38. Why: the pin is
    /// a 2 unit button, so its width follows the grid like the other widths do.
    @Test("the pin width is 38 points, two grid units")
    func pinWidthIsTwoGridUnits() {
        #expect(ItemDefaults.pinWidth == 38)
        #expect(ItemDefaults.pinWidth == WidthUnits.width(units: 2))
    }

    /// Input: two 100 point buttons in a 500 point bar, gap 6, edge inset 14 and the
    /// 148 point switch, laid out once with `pinWidth: nil` and once with that argument
    /// left out. Expected: the two results are equal, with the items at x 14 and 120,
    /// the switch at index 2 and x 338, and nothing dropped. Why: nil means no pin, so a
    /// caller that pins nothing keeps the layout it has today.
    @Test("a nil pin width gives the layout the layout gives without that argument")
    func nilPinWidthMatchesLeavingItOut() {
        let items = EditFixtures.twoButtonLayer()
        let plain = LayoutEngine.layout(items, width: 500, gap: 6, edgeInset: 14, switchWidth: 148)
        let withoutPin = LayoutEngine.layout(
            items, width: 500, gap: 6, edgeInset: 14, switchWidth: 148, pinWidth: nil)
        #expect(withoutPin == plain)
        #expect(placement(withoutPin, at: 2) == Placement(index: 2, x: 338, width: 148))
    }

    /// Input: two 100 point buttons in a 500 point bar, gap 6, edge inset 14,
    /// switchWidth 148 and pinWidth 38. Expected: item 0 at x 14 and width 100, item 1
    /// at x 120 and width 100, the switch at index 2 and x 338, the pin at index 3 and
    /// x 294, and nothing dropped. Arithmetic: the right-end block is 38 + 6 + 148 =
    /// 192, it ends at 500 - 14 = 486 and so starts at 294, and the switch follows the
    /// pin after one gap: 294 + 38 + 6 = 338. Why: the pin sits left of the switch with
    /// one gap between them, and the block sits at the right inset.
    @Test("the pin sits left of the switch, and the block of both ends at the right inset")
    func pinSitsLeftOfTheSwitch() {
        let items = EditFixtures.twoButtonLayer()
        let result = LayoutEngine.layout(
            items, width: 500, gap: 6, edgeInset: 14, switchWidth: 148, pinWidth: 38)
        #expect(result.placements.map(\.index).sorted() == [0, 1, 2, 3])
        #expect(placement(result, at: 0) == Placement(index: 0, x: 14, width: 100))
        #expect(placement(result, at: 1) == Placement(index: 1, x: 120, width: 100))
        #expect(placement(result, at: 2) == Placement(index: 2, x: 338, width: 148))
        #expect(placement(result, at: 3) == Placement(index: 3, x: 294, width: 38))
        #expect(result.dropped == 0)
    }

    /// Input: four 100 point buttons in a 380 point bar with no margins (gap 0, edge
    /// inset 0) and the 148 point switch. Expected: without a pin, two buttons are drawn
    /// and two are dropped, since 200 + 148 = 348 fits while three need 448. With the
    /// 38 point pin, one button is drawn and three are dropped, since two would need
    /// 200 + 148 + 38 = 386, over 380, while one needs 100 + 148 + 38 = 286. The kept
    /// button is at x 0, the pin at index 5 and x 194, the switch at index 4 and x 232:
    /// the block is 38 + 148 = 186 with no gap, and it ends at 380. Why: the pin counts
    /// in the drop check wherever the switch counts.
    @Test("the pin drops one more button than the switch alone does")
    func pinDropsOneItemMoreThanTheSwitchAlone() {
        let items = EditFixtures.fourButtonLayer()
        let withoutPin = LayoutEngine.layout(items, width: 380, switchWidth: 148)
        #expect(withoutPin.dropped == 2)
        let withPin = LayoutEngine.layout(items, width: 380, switchWidth: 148, pinWidth: 38)
        #expect(withPin.dropped == 3)
        #expect(withPin.placements.map(\.index).sorted() == [0, 4, 5])
        #expect(placement(withPin, at: 0) == Placement(index: 0, x: 0, width: 100))
        #expect(placement(withPin, at: 5) == Placement(index: 5, x: 194, width: 38))
        #expect(placement(withPin, at: 4) == Placement(index: 4, x: 232, width: 148))
    }

    /// Input: one 100 point button in a 300 point bar, gap 6, edge inset 14, no switch
    /// (switchWidth nil) and a 38 point pin. Expected: the button at index 0, x 14 and
    /// width 100, and the pin as the only other placement, at index 2 (items.count + 1),
    /// x 248 and width 38, nothing dropped. Arithmetic: with the pin alone the right-end
    /// block is the pin, 38 points, it ends at 300 - 14 = 286 and so starts at
    /// 286 - 38 = 248. Why: the pin keeps index items.count + 1 even with no switch, so
    /// its index depends on nothing else the bar draws.
    @Test("a pin with no switch is the last placement, at index items.count + 1")
    func pinWithNoSwitchTakesTheRightEnd() {
        let items = [EditFixtures.button("a", width: 100)]
        let result = LayoutEngine.layout(
            items, width: 300, gap: 6, edgeInset: 14, switchWidth: nil, pinWidth: 38)
        #expect(result.placements.map(\.index).sorted() == [0, 2])
        #expect(placement(result, at: 0) == Placement(index: 0, x: 14, width: 100))
        #expect(placement(result, at: 2) == Placement(index: 2, x: 248, width: 38))
        #expect(result.dropped == 0)
    }

    /// Input: no items, width 100, gap 6, edge inset 0, switchWidth 148 and pinWidth 38.
    /// Expected: the pin at index 1 and x 0, the switch at index 0 and x 44, nothing
    /// dropped. Arithmetic: the block is 38 + 6 + 148 = 192, wider than the room of
    /// 100 - 0 = 100, so it starts at x 0 and overflows, and the switch follows the pin
    /// after one gap: 0 + 38 + 6 = 44. Why: a right-end block too wide to fit keeps
    /// today's rule for the switch alone, which is x 0 and an overflow.
    @Test("a right-end block wider than the room starts at x 0 and overflows")
    func blockWiderThanRoomStartsAtZeroAndOverflows() {
        let result = LayoutEngine.layout([], width: 100, gap: 6, edgeInset: 0, switchWidth: 148, pinWidth: 38)
        #expect(result.placements.map(\.index).sorted() == [0, 1])
        #expect(placement(result, at: 1) == Placement(index: 1, x: 0, width: 38))
        #expect(placement(result, at: 0) == Placement(index: 0, x: 44, width: 148))
        #expect(result.dropped == 0)
    }

    /// Input: one flexible item (minimum 50, preferred 400) in a 400 point bar, gap 6,
    /// edge inset 14, switchWidth 148 and pinWidth 38. Expected: the item at index 0, x
    /// 14 and width 174, the pin at index 2, x 194 and width 38, the switch at index 1,
    /// x 238 and width 148, and nothing dropped. Arithmetic: the room is 400 - 28 = 372,
    /// the right-end block is 38 + 6 + 148 = 192, one gap of 6 comes before it and none
    /// after, so the item gets 372 - 192 - 6 = 174, which is 226 below its preferred
    /// width and above its minimum of 50. The block ends at 400 - 14 = 386 and so starts
    /// at 194, and the switch is at 194 + 38 + 6 = 238. Why: the pin takes room from the
    /// flexible items, as the switch does.
    @Test("a flexible item shrinks for the pin as it shrinks for the switch")
    func flexibleItemShrinksForThePin() {
        let items = [flexibleItem("f", minimum: 50, preferred: 400)]
        let result = LayoutEngine.layout(
            items, width: 400, gap: 6, edgeInset: 14, switchWidth: 148, pinWidth: 38)
        #expect(result.placements.map(\.index).sorted() == [0, 1, 2])
        #expect(placement(result, at: 0) == Placement(index: 0, x: 14, width: 174))
        #expect(placement(result, at: 2) == Placement(index: 2, x: 194, width: 38))
        #expect(placement(result, at: 1) == Placement(index: 1, x: 238, width: 148))
        #expect(result.dropped == 0)
    }

    /// Input: two 100 point buttons in a 500 point bar, gap 6, edge inset 14, with no
    /// switch and no pin, laid out once with `pinWidth: nil` and once with that argument
    /// left out. Expected: the two results are equal, with two placements only, at
    /// indices 0 and 1 and x 14 and 120, nothing dropped. Why: with neither the switch
    /// nor the pin there is no right-end block, so the bar holds its items only.
    @Test("with no switch and no pin the layout places nothing beside the items")
    func noSwitchAndNoPinPlacesNothingElse() {
        let items = EditFixtures.twoButtonLayer()
        let plain = LayoutEngine.layout(items, width: 500, gap: 6, edgeInset: 14, switchWidth: nil)
        let withoutPin = LayoutEngine.layout(
            items, width: 500, gap: 6, edgeInset: 14, switchWidth: nil, pinWidth: nil)
        #expect(withoutPin == plain)
        #expect(withoutPin.placements.map(\.index) == [0, 1])
        #expect(withoutPin.placements.map(\.x) == [14, 120])
        #expect(withoutPin.dropped == 0)
    }
}
