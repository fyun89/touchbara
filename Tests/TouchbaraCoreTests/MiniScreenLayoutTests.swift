import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen layout")
struct MiniScreenLayoutTests {
    /// The built-in display in top-left global coordinates: 1736 by 1133 points, its corner at the origin.
    static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)
    /// The bar row: 40 points tall at the bottom of the display, so its top edge is at y 1093.
    static let barRow = CGRect(x: 0, y: 1093, width: 1736, height: 40)
    /// The gap between the bar's top edge and the panel or the notch (BarTheme.popupGap).
    static let gap: CGFloat = 6

    /// The shown panel on `side` at the given map width, on the display and bar row above.
    static func panel(side: MiniScreenSide, mapWidth: CGFloat = 260) -> CGRect {
        MiniScreenLayout.panelFrame(
            side: side, display: display, barRow: barRow, gap: gap, mapWidth: mapWidth)
    }

    @Test("the right panel is flush with the right edge and its bottom edge is the gap above the bar")
    func rightPanelFrame() {
        // Input: the 1736 by 1133 display, the bar row at y 1093, a gap of 6 and a 260 point map on the right side.
        // Expected: 284 wide (24 strip plus 260 map) and 170 tall (260 times 1133 over 1736, rounded), at x 1452 and
        // y 917, so its bottom edge is at y 1087, 6 points above the bar's top edge.
        #expect(Self.panel(side: .right) == CGRect(x: 1452, y: 917, width: 284, height: 170))
    }

    @Test("the left panel is flush with the left edge and has the same size and height")
    func leftPanelFrame() {
        // Input: the same display and bar row, with the map on the left side. Expected: the same 284 by 170 frame at
        // x 0, so the panel starts at the screen's left edge.
        #expect(Self.panel(side: .left) == CGRect(x: 0, y: 917, width: 284, height: 170))
    }

    @Test("the bottom edge follows the gap that is passed in")
    func bottomEdgeFollowsTheGap() {
        // Input: a gap of 10 instead of 6. Expected: the panel's bottom edge at y 1083, 10 points above the bar's top.
        let frame = MiniScreenLayout.panelFrame(
            side: .right, display: Self.display, barRow: Self.barRow, gap: 10, mapWidth: 260)
        #expect(frame.maxY == 1083)
    }

    @Test("the map height is the display's aspect ratio times the width, rounded to whole points")
    func mapHeightFollowsTheDisplayAspect() {
        // Input: map widths of 100, 260 and 300 on the 1736 by 1133 display. Expected: 65, 170 and 196 points, from
        // 65.26, 169.68 and 195.80 before rounding.
        #expect(MiniScreenLayout.mapHeight(width: 100, display: Self.display) == 65)
        #expect(MiniScreenLayout.mapHeight(width: 260, display: Self.display) == 170)
        #expect(MiniScreenLayout.mapHeight(width: 300, display: Self.display) == 196)
    }

    @Test("the widest map, 868 points, is 567 points tall, the maximum height")
    func widestMapHeightIsTheMaximum() {
        // Input: a map 868 points wide, half the 1736 point display width, on the 1736 by 1133 display. Expected: 567
        // points. The exact height is 566.5, a tie that rounds away from zero to 567.
        #expect(MiniScreenLayout.mapHeight(width: 868, display: Self.display) == 567)
    }

    @Test(
        "on the right side the strip is left of the map, with the grip at its top and the hide control below")
    func regionsOnTheRightSide() {
        // Input: the shown right panel at 260 points. Expected: the grip 24 by 24 at the panel's top-left corner, the
        // hide control filling the rest of the strip (24 by 146), and the map 260 by 170 to the right of the strip.
        let regions = MiniScreenLayout.regions(side: .right, panel: Self.panel(side: .right))
        #expect(regions.grip == CGRect(x: 1452, y: 917, width: 24, height: 24))
        #expect(regions.hide == CGRect(x: 1452, y: 941, width: 24, height: 146))
        #expect(regions.map == CGRect(x: 1476, y: 917, width: 260, height: 170))
    }

    @Test("on the left side the strip is right of the map, with the grip at its top right")
    func regionsOnTheLeftSide() {
        // Input: the shown left panel at 260 points. Expected: the grip 24 by 24 at the panel's top-right corner, the
        // hide control below it (24 by 146), and the map 260 by 170 to the left of the strip.
        let regions = MiniScreenLayout.regions(side: .left, panel: Self.panel(side: .left))
        #expect(regions.grip == CGRect(x: 260, y: 917, width: 24, height: 24))
        #expect(regions.hide == CGRect(x: 260, y: 941, width: 24, height: 146))
        #expect(regions.map == CGRect(x: 0, y: 917, width: 260, height: 170))
    }

    @Test("the hidden right panel is moved fully off the right edge, with the same size and height")
    func hiddenRightPanelIsOffTheEdge() {
        // Input: the shown right panel. Expected: the same 284 by 170 frame at x 1736, the display's right edge, so
        // nothing of it is on screen.
        let shown = Self.panel(side: .right)
        let hidden = MiniScreenLayout.hiddenFrame(side: .right, panel: shown, display: Self.display)
        #expect(hidden == CGRect(x: 1736, y: 917, width: 284, height: 170))
    }

    @Test("the hidden left panel is moved fully off the left edge, with the same size and height")
    func hiddenLeftPanelIsOffTheEdge() {
        // Input: the shown left panel. Expected: the same 284 by 170 frame at x -284, so its right edge is at x 0 and
        // nothing of it is on screen.
        let shown = Self.panel(side: .left)
        let hidden = MiniScreenLayout.hiddenFrame(side: .left, panel: shown, display: Self.display)
        #expect(hidden == CGRect(x: -284, y: 917, width: 284, height: 170))
    }

    @Test("the right notch is drawn 6 by 44 points against the right edge, 28 points above the bar's top")
    func rightNotchFrames() {
        // Input: the right side, the display and the bar row at y 1093, with a gap of 6. Expected: the drawn notch at
        // x 1730 (6 wide, flush with the right edge) and y 1043 (44 tall), so its centre is at y 1065, 28 points above
        // the bar's top. The touch area is 20 by 64 points, flush with the same edge and centred on the same point.
        let notch = MiniScreenLayout.notch(
            side: .right, display: Self.display, barRow: Self.barRow, gap: Self.gap)
        #expect(notch.drawn == CGRect(x: 1730, y: 1043, width: 6, height: 44))
        #expect(notch.hit == CGRect(x: 1716, y: 1033, width: 20, height: 64))
    }

    @Test("the left notch is drawn against the left edge, with the same height above the bar")
    func leftNotchFrames() {
        // Input: the left side, with the same bar row and gap. Expected: the drawn notch at x 0 and y 1043, and
        // the touch area at x 0 and y 1033, 20 by 64 points.
        let notch = MiniScreenLayout.notch(
            side: .left, display: Self.display, barRow: Self.barRow, gap: Self.gap)
        #expect(notch.drawn == CGRect(x: 0, y: 1043, width: 6, height: 44))
        #expect(notch.hit == CGRect(x: 0, y: 1033, width: 20, height: 64))
    }

    @Test("the touch area of the notch contains the drawn notch on both sides")
    func touchAreaContainsTheDrawnNotch() {
        // Input: the notch on the right and on the left. Expected: each touch area fully contains the drawn notch, so a
        // touch on the drawing always lands in the touch area.
        for side in [MiniScreenSide.right, .left] {
            let notch = MiniScreenLayout.notch(
                side: side, display: Self.display, barRow: Self.barRow, gap: Self.gap)
            #expect(notch.hit.contains(notch.drawn), "the touch area of the \(side) notch holds the drawing")
        }
    }

    @Test("a taller bar moves the panel and the notch up with its top edge")
    func barHeightMovesThePanelAndNotch() {
        // Input: a 60 point bar, so its top edge is at y 1073 instead of 1093. Expected: the right panel's bottom
        // edge at y 1067 and its top at y 897, and the notch centred at y 1045, 28 points above 1073.
        let taller = CGRect(x: 0, y: 1073, width: 1736, height: 60)
        let frame = MiniScreenLayout.panelFrame(
            side: .right, display: Self.display, barRow: taller, gap: Self.gap, mapWidth: 260)
        #expect(frame == CGRect(x: 1452, y: 897, width: 284, height: 170))
        let notch = MiniScreenLayout.notch(side: .right, display: Self.display, barRow: taller, gap: Self.gap)
        #expect(notch.drawn.midY == 1045)
    }
}
