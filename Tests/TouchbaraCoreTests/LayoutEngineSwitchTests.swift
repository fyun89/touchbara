import Testing

@testable import TouchbaraCore

@Suite("The group switch in the layout")
struct LayoutEngineSwitchTests {
    /// Input: two 100-point buttons in a 400-point bar, with the margins (gap 6, edge inset 14) and the 148-point
    /// switch. Expected: the switch is the last placement, at index 2 (the item count), 148 points wide, at x 238.
    /// Arithmetic: 400 - 14 - 148 = 238, so the switch ends 14 points from the right edge. Why: the switch sits at the
    /// right end of the bar, after the items.
    @Test("the implicit switch is the last placement, at index items.count, at the right end")
    func switchIsLastAtTheRightEnd() {
        let result = LayoutEngine.layout(
            EditFixtures.twoButtonLayer(), width: 400, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset)
        #expect(result.placements.last == Placement(index: 2, x: 238, width: 148))
        #expect(result.dropped == 0)
    }

    /// Input: four 100-point buttons in a 328-point bar with the margins. Expected: three buttons are dropped, the
    /// first stays, and the switch is still placed at index 4, the item count. Arithmetic: the room is 328 - 28 = 300.
    /// One button with the switch needs 100 + 148 + 6 = 254, and two need 200 + 148 + 12 = 360, which is over 300.
    /// Why: the switch is never dropped, even when items are dropped beside it.
    @Test("the switch is never dropped, even when three items are dropped beside it")
    func switchSurvivesDroppedItems() {
        let result = LayoutEngine.layout(
            EditFixtures.fourButtonLayer(), width: 328, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset)
        #expect(result.dropped == 3)
        #expect(result.placements.map(\.index) == [0, 4])
    }

    /// Input: two 100-point buttons in a 400-point bar, with no switch width (nil), which is the bar with one group.
    /// Expected: two placements, at indices 0 and 1, and nothing dropped. Why: a bar with one group has no switch, so
    /// the layout places none.
    @Test("with no switch width there is no switch placement")
    func noSwitchWhenSwitchWidthIsNil() {
        let result = LayoutEngine.layout(
            EditFixtures.twoButtonLayer(), width: 400, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset,
            switchWidth: nil)
        #expect(result.placements.map(\.index) == [0, 1])
        #expect(result.dropped == 0)
    }

    /// Input: the 13 prebuilt function-key buttons in a 1034-point bar, with the margins and the 148-point switch.
    /// Expected: nothing dropped, and 14 placements, the last being the switch at index 13 and x 872. Arithmetic: the
    /// buttons take 13 x 60 = 780, the gaps 13 x 6 = 78 (twelve between the buttons and one before the switch), the
    /// switch 148, and the two insets 2 x 14 = 28, which is 780 + 78 + 148 + 28 = 1034. Why: this is the width at which
    /// the default row fills the bar exactly.
    @Test("the default function-key row with its switch fits exactly at 1034 points")
    func functionKeyRowFitsExactlyAt1034() {
        let result = LayoutEngine.layout(
            PrebuiltGroups.functionKeys.items, width: EditFixtures.fullFunctionKeysWidth,
            gap: BarMargins.gap, edgeInset: BarMargins.edgeInset)
        #expect(result.dropped == 0)
        #expect(result.placements.count == 14)
        #expect(result.placements.last == Placement(index: 13, x: 872, width: 148))
    }

    /// Input: the same row at 1033 points, one point narrower. Expected: one button dropped, so 13 placements, the last
    /// being the switch at index 13 and x 871. Arithmetic: the room is 1033 - 28 = 1005, and 13 buttons with the switch
    /// need 780 + 78 + 148 = 1006, one point too many. Twelve buttons with the switch need 720 + 72 + 148 = 940, which
    /// fits. Why: the fit is exact to the point, and the switch counts in it.
    @Test("the default function-key row drops its last button at 1033 points, one point narrower")
    func functionKeyRowDropsOneAt1033() {
        let result = LayoutEngine.layout(
            PrebuiltGroups.functionKeys.items, width: 1033, gap: BarMargins.gap,
            edgeInset: BarMargins.edgeInset)
        #expect(result.dropped == 1)
        #expect(result.placements.count == 13)
        #expect(result.placements.last == Placement(index: 13, x: 871, width: 148))
    }

    /// Input: the same row with no switch width (nil), which is the bar with one group. Expected: nothing dropped at
    /// 886 points, which is 148 points less than the switched row's 1034. Then one button is dropped at 879 points,
    /// and none at 880. Arithmetic: without the switch, 13 buttons and their 12 gaps take 780 + 72 = 852, plus the
    /// two insets of 28, so the row fits from 880 points. The switched row needs 1034, so the difference is 154: the
    /// 148-point switch and the 6-point gap before it. Why: a bar with one group reserves no room for a
    /// switch.
    @Test("without a switch the default row fits at 886 points, and drops one button at 879 points")
    func functionKeyRowWithoutASwitchNeedsLessRoom() {
        let items = PrebuiltGroups.functionKeys.items
        let fits = LayoutEngine.layout(
            items, width: 886, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset, switchWidth: nil)
        #expect(fits.dropped == 0)
        let threshold = LayoutEngine.layout(
            items, width: 880, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset, switchWidth: nil)
        #expect(threshold.dropped == 0)
        let below = LayoutEngine.layout(
            items, width: 879, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset, switchWidth: nil)
        #expect(below.dropped == 1)
    }
}
