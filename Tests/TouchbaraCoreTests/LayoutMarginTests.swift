import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The bar margins: the gap between neighbouring items and the inset at each screen edge. Each test states
/// its input and the positions it expects, so the numbers can be checked by hand. The group switch is 148
/// points, placed last, and it takes a gap before it like any other placement, but no gap comes after it.
@Suite("Layout margins")
struct LayoutMarginTests {
    @Test("the bar margins are a 6 point gap between items and a 14 point inset at each screen edge")
    func barMarginValues() {
        // Input: none. Expected: gap 6 and edge inset 14. The rounded display corners sit in the 14 point inset.
        #expect(BarMargins.gap == 6)
        #expect(BarMargins.edgeInset == 14)
    }

    @Test("zero margins give the same layout as leaving them out")
    func zeroMarginsMatchDefault() {
        // Input: two 100 point items and the switch in a 500 point bar. Expected: with gap 0 and edge inset 0 the
        // result is the same as without the two arguments, so existing callers keep their layout.
        let items = [LayoutEngineTests.fixed100, LayoutEngineTests.fixed100]
        let plain = LayoutEngine.layout(items, width: 500)
        let explicit = LayoutEngine.layout(items, width: 500, gap: 0, edgeInset: 0)
        #expect(explicit == plain)
    }

    @Test("items are separated by the gap and the switch sits 14 points in from the right edge")
    func gapBetweenItemsAndInsetAtEnds() {
        // Input: two 100 point items and the 148 point switch in a 500 point bar, gap 6, edge inset 14.
        // Expected: the first item at x 14, the second at 14 + 100 + 6 = 120, and the switch ends 14 points from the
        // right edge, so it starts at 500 - 14 - 148 = 338. Nothing shrinks and nothing is dropped.
        let items = [LayoutEngineTests.fixed100, LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 500, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [14, 120, 338])
        #expect(LayoutEngineTests.spans(result).map(\.width) == [100, 100, 148])
        #expect(result.dropped == 0)
    }

    @Test("a row that exactly fills the room between the insets keeps its widths")
    func exactFitWithGap() {
        // Input: one 100 point item and the 148 point switch in a 282 point bar, gap 6, edge inset 14. The room
        // between the insets is 282 - 28 = 254, which is exactly 100 + 6 + 148. Expected: the item at x 14, the switch
        // at 282 - 14 - 148 = 120, nothing dropped.
        let items = [LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 282, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [14, 120])
        #expect(LayoutEngineTests.spans(result).map(\.width) == [100, 148])
        #expect(result.dropped == 0)
    }

    @Test("the gap before the switch counts, so an item that fits only without it is dropped")
    func gapBeforeSwitchCountsWhenDropping() {
        // Input: one 100 point item and the 148 point switch in a 276 point bar, gap 6, edge inset 14. The room is
        // 248 and the item needs 100 + 6 + 148 = 254, so it does not fit. Without the gap it would (248 <= 248).
        // Expected: the item is dropped, only the switch remains, at 276 - 14 - 148 = 114.
        let items = [LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 276, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.index) == [1])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [114])
        #expect(result.dropped == 1)
    }

    @Test("gaps and insets together decide how many trailing items are dropped")
    func gapsAndInsetsDecideDrops() {
        // Input: three 100 point items and the 148 point switch in a 400 point bar, gap 6, edge inset 14. The room is
        // 372. Three items need 300 + 3 * 6 + 148 = 466, which does not fit. Two need 200 + 2 * 6 + 148 = 360, which
        // does. Expected: the third item is dropped (dropped 1), the first two keep their places, and the switch is
        // the last placement at index 3 (the item count), at 400 - 14 - 148 = 238.
        let items = [
            LayoutEngineTests.fixed100, LayoutEngineTests.fixed100, LayoutEngineTests.fixed100
        ]
        let result = LayoutEngine.layout(items, width: 400, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.index) == [0, 1, 3])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [14, 120, 238])
        #expect(result.dropped == 1)
    }

    @Test("a flexible item shrinks to leave room for the gap before the switch and both insets")
    func flexibleShrinksAroundMargins() {
        // Input: a flexible item (minimum 50, preferred 200) and the 148 point switch in a 300 point bar, gap 6,
        // edge inset 14. The room is 300 - 28 = 272. The gap before the switch and the switch take 6 + 148 = 154, so
        // the item gets 272 - 154 = 118 points (it gives up 82 of its 150 above the minimum). Expected: width 118 at
        // x 14, and the switch at 300 - 14 - 148 = 138, six points after the item ends.
        let items = [LayoutEngineTests.flexible("f", minimum: 50, preferred: 200)]
        let result = LayoutEngine.layout(items, width: 300, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.width) == [118, 148])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [14, 138])
        #expect(result.dropped == 0)
    }

    @Test("several flexible items shrink in proportion to their room, after the gaps are taken out")
    func proportionalShrinkWithGaps() {
        // Input: flexible items (minimum 0, preferred 100 and 300) and the 148 point switch in a 300 point bar, gap 6,
        // edge inset 14. The room is 272. The two gaps (2 * 6 = 12) and the switch take 160, which leaves 272 - 160 =
        // 112 for the items. They ask for 400, so 288 is given up in proportion to preferred width:
        // 100 - 288 * 100 / 400 = 28 and 300 - 288 * 300 / 400 = 84, which sum to 112.
        // Expected: widths 28, 84 and 148, at x 14, 14 + 28 + 6 = 48 and 300 - 14 - 148 = 138.
        let items = [
            LayoutEngineTests.flexible("small", minimum: 0, preferred: 100),
            LayoutEngineTests.flexible("large", minimum: 0, preferred: 300)
        ]
        let result = LayoutEngine.layout(items, width: 300, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.width) == [28, 84, 148])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [14, 48, 138])
    }

    @Test("a switch wider than the room between the insets is placed at x 0 and overflows, as before")
    func switchWiderThanRoomOverflowsAtZero() {
        // Input: one 100 point item and a 300 point switch (passed as switchWidth) in a 200 point bar, gap 6, edge
        // inset 14. The room is 200 - 28 = 172, and the switch is wider than that. Expected: the item is dropped and
        // the switch sits at x 0 with its full width, the same overflow a switch wider than the bar gets.
        let items = [LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 200, gap: 6, edgeInset: 14, switchWidth: 300)
        #expect(LayoutEngineTests.spans(result).map(\.index) == [1])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0])
        #expect(LayoutEngineTests.spans(result).map(\.width) == [300])
        #expect(result.dropped == 1)
    }

    @Test("a switch narrower than the bar but wider than the room between the insets also goes to x 0")
    func switchInBandAboveRoomStartsAtZero() {
        // Input: no items and a 180 point switch (passed as switchWidth) in a 200 point bar, gap 6, edge inset 14.
        // The room is 172, so the switch does not fit between the insets although it is narrower than the bar.
        // Expected: x 0, which is this reading of "a switch too wide to fit keeps the current overflow at x 0".
        // Right-aligning it would give x 6. With the default 148 point switch the same bar gives x 38, not 0.
        let result = LayoutEngine.layout([], width: 200, gap: 6, edgeInset: 14, switchWidth: 180)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0])
        #expect(result.dropped == 0)
    }

    @Test("a switch alone sits 14 points in from the right edge and gets no gap")
    func switchAloneKeepsEdgeInset() {
        // Input: no items and the 148 point switch in a 500 point bar, gap 6, edge inset 14. Expected: x 338, which is
        // 500 - 14 - 148, because no item sits before it, so no gap is reserved for it.
        let result = LayoutEngine.layout([], width: 500, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.x) == [338])
        #expect(result.dropped == 0)
    }

    @Test("a bar narrower than the two insets drops the items and keeps the switch at x 0")
    func barNarrowerThanInsets() {
        // Input: one 100 point item and the 148 point switch in a 20 point bar, gap 6, edge inset 14. The room is -8.
        // Expected: the item is dropped and the switch, the last placement at index 1, sits at x 0 with its width.
        let items = [LayoutEngineTests.fixed100]
        let result = LayoutEngine.layout(items, width: 20, gap: 6, edgeInset: 14)
        #expect(LayoutEngineTests.spans(result).map(\.index) == [1])
        #expect(LayoutEngineTests.spans(result).map(\.x) == [0])
        #expect(result.dropped == 1)
    }

    @Test("every prebuilt group fits the probed Touch Bar width with the bar margins and drops nothing")
    func defaultLayersFitWithMargins() {
        // Input: each prebuilt group at the 1085 point width measured on the development Mac, with the bar margins
        // and the 148 point group switch passed. Expected: nothing dropped. The function-key row is 13 buttons of 60
        // points (780), 13 gaps of 6 points (78, one between each of the 14 placements) and the switch (148), 1006
        // in all, inside a room of 1085 - 28 = 1057, so 51 points are to spare. The media keys row is 7 buttons of
        // 60 and a slider of 240 (660), 8 gaps (48) and the switch, 856 in all, inside the same room.
        for group in PrebuiltGroups.all {
            let result = LayoutEngine.layout(
                group.items, width: PrebuiltGroupLayoutTests.probedTouchBarWidth, gap: BarMargins.gap,
                edgeInset: BarMargins.edgeInset, switchWidth: ItemDefaults.groupSwitchWidth)
            #expect(result.dropped == 0, "\(group.id.rawValue)")
        }
    }

    @Test("the function-key row with 64 point buttons fills 1086 points exactly and drops one item at 1085")
    func functionKeysWith64PointButtonsFitExactlyAt1086() {
        // Input: the function-key row with every item at an explicit 64 point width, with the bar margins and the
        // 148 point switch. The row is 13 items, 13 gaps of 6 (one before the switch) and the switch: 13 * 64 + 13 * 6
        // + 148 = 910 + 148 = 1058 points. At width 1086 the room between the insets is 1086 - 28 = 1058. Expected:
        // nothing dropped at 1086, and the switch ends 14 points from the right edge, so it starts at
        // 1086 - 14 - 148 = 924. At width 1085 the room is 1057, so one item is dropped. Why: the 60 point defaults
        // leave 51 points spare at 1085, so they never reach the exact-fit boundary that 64 point buttons hit at 1086.
        let layer = PrebuiltGroups.functionKeys.items.map { EditFixtures.withWidth($0, 64) }
        let exact = LayoutEngine.layout(
            layer, width: 1086, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset)
        #expect(exact.dropped == 0)
        #expect(LayoutEngineTests.spans(exact).last?.x == 1086 - BarMargins.edgeInset - 148)
        let tighter = LayoutEngine.layout(
            layer, width: 1085, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset)
        #expect(tighter.dropped == 1)
    }
}
