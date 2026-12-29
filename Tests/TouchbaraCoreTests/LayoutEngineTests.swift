import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The layout tests pass items only. The group switch is not an item: it is the implicit switch, 148 points
/// (`ItemDefaults.groupSwitchWidth`, 7 grid units), placed last at index `items.count`, and the default argument
/// counts it. A test that needs another width passes `switchWidth:`, and `switchWidth: nil` means no switch.
@Suite("Layout engine")
struct LayoutEngineTests {
    static let fixed100 = BarItem(id: "a", kind: .spacer, width: .fixed(100))

    static func flexible(_ id: String, minimum: CGFloat, preferred: CGFloat) -> BarItem {
        BarItem(id: id, kind: .spacer, width: .flexible(minimum: minimum, preferred: preferred))
    }

    static func spans(_ result: LayoutResult) -> [Placement] {
        result.placements
    }

    @Test("no items gives no placements and nothing dropped")
    func emptyLayout() {
        // Input: no items, no switch (switchWidth nil), a 300 point bar. Expected: no placements, nothing dropped.
        // Why: with no switch passed, an empty group lays out nothing.
        let result = LayoutEngine.layout([], width: 300, switchWidth: nil)
        #expect(result.placements.isEmpty)
        #expect(result.dropped == 0)
    }

    @Test("items that fit keep their widths, start at the left and the switch sits at the right end")
    func fitsWithSwitchAtRight() {
        // Input: two 100 point items and the 148 point switch in a 500 point bar. Expected: the items at x 0 and
        // 100 with their widths, and the switch at x 500 - 148 = 352 with width 148. Nothing is dropped.
        let items = [LayoutEngineTests.fixed100, LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 500)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0, 100, 352])
        #expect(LayoutEngineTests.spans(result).map(\.width) == [100, 100, 148])
        #expect(result.dropped == 0)
    }

    @Test("items that exactly fill the width are kept without shrinking")
    func exactFit() {
        // Input: one 100 point item and the 148 point switch in a 248 point bar. Expected: the item at x 0 and the
        // switch at x 248 - 148 = 100, nothing dropped. Why: 100 + 148 = 248, so the row fills the bar exactly.
        let items = [LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 248)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0, 100])
        #expect(result.dropped == 0)
    }

    @Test("a flexible item takes its preferred width when there is room and is not grown")
    func flexibleKeepsPreferredWithRoom() {
        // Input: a flexible item (minimum 50, preferred 200) and the switch in a 1000 point bar. Expected: the item
        // keeps 200 and the switch is 148 wide at x 1000 - 148 = 852. Why: 200 fits in the 852 points before the
        // switch, so nothing shrinks.
        let items = [LayoutEngineTests.flexible("f", minimum: 50, preferred: 200)]
        let result = LayoutEngine.layout(items, width: 1000)
        #expect(LayoutEngineTests.spans(result).map(\.width) == [200, 148])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0, 852])
    }

    @Test("a flexible item shrinks to make the row fit before anything is dropped")
    func flexibleShrinks() {
        // Input: a 100 point item, a flexible item (minimum 50, preferred 200) and the switch in a 300 point bar.
        // Expected: the room left for items is 300 - 148 = 152, the fixed item takes 100 and the flexible item gets
        // 300 - 100 - 148 = 52. The flexible item gave up 200 - 52 = 148 of its room above its minimum (150).
        // Positions: the fixed item at 0, the flexible item at 100 and the switch at 300 - 148 = 152. Nothing dropped.
        let items = [
            LayoutEngineTests.fixed100, LayoutEngineTests.flexible("f", minimum: 50, preferred: 200)
        ]
        let result = LayoutEngine.layout(items, width: 300)
        #expect(LayoutEngineTests.spans(result).map(\.width) == [100, 52, 148])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0, 100, 152])
        #expect(result.dropped == 0)
    }

    @Test("several flexible items shrink in proportion to the room each has above its minimum")
    func flexibleShrinkProportional() {
        // Input: two flexible items (minimum 0, preferred 100 and 300) and the switch in a 300 point bar. Expected:
        // the items get 300 - 148 = 152 between them, against 400 asked, so 400 - 152 = 248 is given up in proportion
        // to each item's room (100 and 300, of 400 in all). Widths 100 - 248 * 100 / 400 = 38 and
        // 300 - 248 * 300 / 400 = 114, which sum to 152. The switch sits at x 152. Nothing dropped.
        let items = [
            LayoutEngineTests.flexible("small", minimum: 0, preferred: 100),
            LayoutEngineTests.flexible("large", minimum: 0, preferred: 300)
        ]
        let result = LayoutEngine.layout(items, width: 300)
        #expect(LayoutEngineTests.spans(result).map(\.width) == [38, 114, 148])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0, 38, 152])
    }

    @Test("a flexible item that cannot reach its minimum is dropped, and the count reports it")
    func flexibleDroppedWhenMinimumDoesNotFit() {
        // Input: a 100 point item, a flexible item (minimum 150, preferred 200) and the switch in a 250 point bar.
        // Expected: the flexible item is dropped, because 100 + 150 + 148 = 398 does not fit and 100 + 148 = 248 does.
        // The switch is the last placement at index 2 (the item count), at x 250 - 148 = 102. Dropped 1.
        let items = [
            LayoutEngineTests.fixed100,
            LayoutEngineTests.flexible("f", minimum: 150, preferred: 200)
        ]
        let result = LayoutEngine.layout(items, width: 250)
        #expect(LayoutEngineTests.spans(result).map(\.index) == [0, 2])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0, 102])
        #expect(result.dropped == 1)
    }

    @Test("trailing items are dropped one by one until the rest fits")
    func dropsTrailingItems() {
        // Input: three 100 point items and the switch in a 250 point bar. Expected: the two trailing items go, since
        // 300 + 148 and 200 + 148 do not fit and 100 + 148 = 248 does. The first item stays at x 0 and the switch is
        // the last placement at index 3, at x 250 - 148 = 102. Dropped 2.
        let items = [
            LayoutEngineTests.fixed100,
            LayoutEngineTests.fixed100,
            LayoutEngineTests.fixed100
        ]
        let result = LayoutEngine.layout(items, width: 250)
        #expect(LayoutEngineTests.spans(result).map(\.index) == [0, 3])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0, 102])
        #expect(result.dropped == 2)
    }

    @Test("the group switch is never dropped, even when it is the only placement left")
    func switchSurvivesDropping() {
        // Input: a 100 point item and the switch in a 50 point bar. Expected: the item is dropped and the switch
        // stays, as the last placement at index 1. It is wider than the bar, so it sits at x 0. Dropped 1.
        let items = [LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 50)
        #expect(LayoutEngineTests.spans(result).map(\.index) == [1])
        #expect(result.dropped == 1)
    }

    @Test("a switch wider than the bar is placed at x 0 and overflows instead of disappearing")
    func switchOverflowsWhenTooWide() {
        // Input: no items and the 148 point switch in a 60 point bar. Expected: the switch at x 0 with its full
        // width of 148, nothing dropped. Why: a switch wider than the bar overflows instead of disappearing.
        let result = LayoutEngine.layout([], width: 60)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0])
        #expect(LayoutEngineTests.spans(result).map(\.width) == [148])
        #expect(result.dropped == 0)
    }

    @Test("a bar with only the switch places it at the right end")
    func switchOnly() {
        // Input: no items and the 148 point switch in a 500 point bar. Expected: the switch at x 500 - 148 = 352.
        let result = LayoutEngine.layout([], width: 500)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [352])
        #expect(result.dropped == 0)
    }
}
