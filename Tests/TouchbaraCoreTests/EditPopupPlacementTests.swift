import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The rule that places the Edit Bar popup beside the bar: above the bar when the display has room for it there,
/// and below the bar when it does not. A group tab strip between the bar and the popup adds its height to the
/// distance from the bar, so the popup sits further out when the strip shows, and the room the popup needs above
/// the bar counts the strip too. Every case uses a bar row 30 points tall and a popup 200 points tall with a gap of
/// 6 points, so each expected number can be checked by hand. Coordinates are top-left global, like the bar's row.
@Suite("Where the edit popup sits beside the bar")
struct EditPopupPlacementTests {
    /// The popup's height, the gap between the bar and the popup, and the strip's height in these cases.
    private static let popupHeight: CGFloat = 200
    private static let gap: CGFloat = 6
    private static let stripHeight: CGFloat = 22

    /// A bar row 30 points tall, 800 points wide, whose top edge is at `top`.
    private static func barRow(top: CGFloat) -> CGRect {
        CGRect(x: 100, y: top, width: 800, height: 30)
    }

    /// The main display, whose top edge is at y 0.
    private static let mainDisplay = CGRect(x: 0, y: 0, width: 1000, height: 800)

    /// Input: a bar row whose top edge is at y 500, no strip, and the main display. Expected: the popup's top at y
    /// 294 and not below the bar, which is the gap of 6 and the popup's 200 points above the bar's top edge. Why: with
    /// one group there is no strip, so the popup keeps the place it always had.
    @Test("with no strip the popup keeps its place above the bar")
    func noStripKeepsThePlaceAboveTheBar() {
        let position = EditPopupPlacement.position(
            barRow: Self.barRow(top: 500), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: 0)
        #expect(position == EditPopupPlacement.Position(top: 294, isBelowBar: false))
    }

    /// Input: the same bar row with a strip of 22 points. Expected: the popup's top at y 272, 22 points higher than
    /// without the strip. Why: the strip sits between the bar and the popup, so the popup moves further from the bar
    /// by the strip's height.
    @Test("a strip moves the popup further above the bar by its height")
    func stripMovesThePopupUpByItsHeight() {
        let position = EditPopupPlacement.position(
            barRow: Self.barRow(top: 500), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: Self.stripHeight)
        #expect(position == EditPopupPlacement.Position(top: 272, isBelowBar: false))
    }

    /// Input: a bar row whose top edge is at y 228, with a strip, so the popup would start at y 0, exactly the top of
    /// the display. Expected: the popup's top at y 0 and above the bar. Why: a popup that fits to the last point
    /// stays above, since the rule moves it below only when it would start above the display.
    @Test("a popup that fits exactly above the bar with the strip stays above")
    func popupThatFitsExactlyStaysAbove() {
        let position = EditPopupPlacement.position(
            barRow: Self.barRow(top: 228), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: Self.stripHeight)
        #expect(position == EditPopupPlacement.Position(top: 0, isBelowBar: false))
    }

    /// Input: a bar row whose top edge is at y 227, one point higher, with a strip. Expected: the popup below the bar,
    /// with its top at y 285, which is the bar's bottom edge at 257 plus the gap of 6 and the strip's 22. Why: one
    /// point short of the room above sends the popup below, and below the strip hangs from the bar's bottom edge too.
    @Test("one point short of the room above puts the popup below the bar, under the strip")
    func oneSmallStepShortPutsThePopupBelow() {
        let position = EditPopupPlacement.position(
            barRow: Self.barRow(top: 227), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: Self.stripHeight)
        #expect(position == EditPopupPlacement.Position(top: 285, isBelowBar: true))
    }

    /// Input: a bar row whose top edge is at y 206, so the popup alone would fit above exactly at y 0, and the same row
    /// with a strip. Expected: without the strip the popup is above at y 0, and with the strip it is below at y 264.
    /// Why: the strip needs its own room above the bar, so it can send a popup below that fitted without it.
    @Test("the strip alone can send a popup below where the popup alone fits above")
    func stripSendsThePopupBelowWhereItAloneFits() {
        let alone = EditPopupPlacement.position(
            barRow: Self.barRow(top: 206), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: 0)
        let withStrip = EditPopupPlacement.position(
            barRow: Self.barRow(top: 206), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: Self.stripHeight)
        #expect(alone == EditPopupPlacement.Position(top: 0, isBelowBar: false))
        #expect(withStrip == EditPopupPlacement.Position(top: 264, isBelowBar: true))
    }

    /// Input: a bar row whose top edge is at y 100, so no room is left above, with a strip. Expected: below the bar,
    /// with the popup's top at y 158, which is the bar's bottom edge at 130 plus the gap of 6 and the strip's 22.
    /// Why: the strip hangs from the bar's bottom edge and the popup sits below it, so the popup is pushed down by the
    /// same 22 points as it is pushed up above the bar.
    @Test("below the bar the popup sits under the strip, pushed down by its height")
    func belowTheBarTheStripComesBeforeThePopup() {
        let position = EditPopupPlacement.position(
            barRow: Self.barRow(top: 100), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: Self.stripHeight)
        #expect(position == EditPopupPlacement.Position(top: 158, isBelowBar: true))
    }

    /// Input: the same bar row at y 100 with no strip. Expected: below the bar with the popup's top at y 136, the
    /// bar's bottom edge plus the gap of 6. Why: with one group there is no strip below the bar either, so the popup
    /// keeps the gap it always had.
    @Test("below the bar with no strip the popup keeps the plain gap")
    func belowTheBarWithNoStripKeepsThePlainGap() {
        let position = EditPopupPlacement.position(
            barRow: Self.barRow(top: 100), display: Self.mainDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: 0)
        #expect(position == EditPopupPlacement.Position(top: 136, isBelowBar: true))
    }

    /// Input: a display whose top edge is at y -800, which sits above the main display, and a bar row at y -700 with a
    /// strip. Expected: below the bar with the popup's top at y -642. Why: the room is measured from the top edge of
    /// the display the bar is on, not from y 0, so a bar on a display above the main one is placed by its own room.
    @Test("the room above is measured from the bar's own display")
    func roomIsMeasuredFromTheBarsOwnDisplay() {
        let upperDisplay = CGRect(x: 0, y: -800, width: 1000, height: 800)
        let position = EditPopupPlacement.position(
            barRow: Self.barRow(top: -700), display: upperDisplay, popupHeight: Self.popupHeight,
            gap: Self.gap, stripHeight: Self.stripHeight)
        #expect(position == EditPopupPlacement.Position(top: -642, isBelowBar: true))
    }
}
