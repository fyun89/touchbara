import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen sizing")
struct MiniScreenSizingTests {
    /// The built-in display's width in points, as in the layout tests. Half of it is 868.
    static let displayWidth: CGFloat = 1736

    @Test("a width inside the limits is kept as it is")
    func widthInsideTheLimitsIsKept() {
        // Input: a width of 260 points on the 1736 point display. Expected: 260, unchanged.
        #expect(MiniScreenSizing.clampedWidth(260, displayWidth: Self.displayWidth) == 260)
    }

    @Test("100 points is the narrowest map: 100 passes unchanged, and 99 is raised to 100")
    func narrowestWidth() {
        // Input: widths of 100 and 99 on the 1736 point display. Expected: 100 for 100, and 100 for 99.
        #expect(MiniScreenSizing.clampedWidth(100, displayWidth: Self.displayWidth) == 100)
        #expect(MiniScreenSizing.clampedWidth(99, displayWidth: Self.displayWidth) == 100)
    }

    @Test("half the display width is the widest map: 868 passes unchanged, and 869 is cut to 868")
    func widestWidth() {
        // Input: widths of 868 and 869 on the 1736 point display, whose half is 868. Expected: 868 for 868, and 868
        // for 869.
        #expect(MiniScreenSizing.clampedWidth(868, displayWidth: Self.displayWidth) == 868)
        #expect(MiniScreenSizing.clampedWidth(869, displayWidth: Self.displayWidth) == 868)
    }

    @Test("a display change re-clamps the width to the new display's half")
    func displayChangeReclampsTheWidth() {
        // Input: a 400 point map, first on the 1736 point display, then on a 600 point display, whose half is 300.
        // Expected: 400 on the first display, and 300 on the second.
        #expect(MiniScreenSizing.clampedWidth(400, displayWidth: Self.displayWidth) == 400)
        #expect(MiniScreenSizing.clampedWidth(400, displayWidth: 600) == 300)
    }

    @Test("a grip drag away from the right edge widens the map on the right side")
    func dragAwayFromTheRightEdgeWidens() {
        // Input: a 260 point map on the right side, with the grip dragged 40 points to the left, away from the edge.
        // Expected: 300 points.
        let width = MiniScreenSizing.widthAfterGripDrag(
            startWidth: 260, dragX: -40, side: .right, displayWidth: Self.displayWidth)
        #expect(width == 300)
    }

    @Test("a grip drag toward the right edge narrows the map on the right side")
    func dragTowardTheRightEdgeNarrows() {
        // Input: a 260 point map on the right side, with the grip dragged 40 points to the right, toward the edge.
        // Expected: 220 points.
        let width = MiniScreenSizing.widthAfterGripDrag(
            startWidth: 260, dragX: 40, side: .right, displayWidth: Self.displayWidth)
        #expect(width == 220)
    }

    @Test("on the left side the grip sits on the right, so dragging it right widens the map")
    func leftSideDragToTheRightWidens() {
        // Input: a 260 point map on the left side, with the grip dragged 40 points to the right, away from the left
        // edge. Expected: 300 points.
        let width = MiniScreenSizing.widthAfterGripDrag(
            startWidth: 260, dragX: 40, side: .left, displayWidth: Self.displayWidth)
        #expect(width == 300)
    }

    @Test("a grip drag past a limit stops at the limit")
    func dragPastTheLimitsStopsAtTheLimits() {
        // Input: a 260 point map dragged 200 points toward the edge, to 60 points, and 2 000 points away from it,
        // to 2 260 points before the limit. Expected: 100 points for the first, and 868 points for the second.
        let narrow = MiniScreenSizing.widthAfterGripDrag(
            startWidth: 260, dragX: 200, side: .right, displayWidth: Self.displayWidth)
        let wide = MiniScreenSizing.widthAfterGripDrag(
            startWidth: 260, dragX: -2_000, side: .right, displayWidth: Self.displayWidth)
        #expect(narrow == 100)
        #expect(wide == 868)
    }

    @Test("a grip drag keeps the bottom corner on the screen edge fixed and keeps the aspect")
    func gripDragKeepsTheCornerAndTheAspect() {
        // Input: the right panel at 260 points, then the grip dragged 40 points to the left, to 300 points, on the
        // 1736 by 1133 display with the bar row at y 1093 and a gap of 6. Expected: the bottom-right corner stays at
        // (1736, 1087) in both frames, and the map's height over its width matches the display's within 0.01.
        let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)
        let barRow = CGRect(x: 0, y: 1093, width: 1736, height: 40)
        let newWidth = MiniScreenSizing.widthAfterGripDrag(
            startWidth: 260, dragX: -40, side: .right, displayWidth: Self.displayWidth)
        let before = MiniScreenLayout.panelFrame(
            side: .right, display: display, barRow: barRow, gap: 6, mapWidth: 260)
        let after = MiniScreenLayout.panelFrame(
            side: .right, display: display, barRow: barRow, gap: 6, mapWidth: newWidth)
        #expect(after.maxX == before.maxX && after.maxY == before.maxY)
        let map = MiniScreenLayout.regions(side: .right, panel: after).map
        #expect(abs(map.height / map.width - display.height / display.width) < 0.01)
    }
}
