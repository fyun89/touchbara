import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen bar report")
struct MiniScreenBarReportTests {
    // A 1736 by 1133 built-in display, with the bar's row on its bottom edge. Both are top-left global
    // points: the row's top edge is at 1073 and its bottom edge is the display's bottom edge at 1133.
    private let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)
    private let row = CGRect(x: 0, y: 1073, width: 1736, height: 60)

    @Test("a shown bar is reported with its display and row as given, in the same top-left points")
    func shownBarKeepsItsPoints() {
        // Input: the display and the row, with the bar shown. Expected: a bar with that display and
        // row, unchanged. The row's top edge stays at 1073, because the mini screen puts its panel above
        // that edge. A flip to AppKit's bottom-left origin would move the edge and put the panel on
        // the wrong side of the bar.
        let bar = MiniScreenBar.reported(display: display, row: row, isHidden: false)
        #expect(bar == MiniScreenBar(display: display, row: row))
        #expect(bar?.row.minY == 1073)
    }

    @Test("a bar hidden by a full screen window is reported as no bar, so the mini screen hides")
    func hiddenBarIsNoBar() {
        // Input: the same display and row, with the bar hidden. Expected: nil, which takes the bar
        // away from the mini screen.
        #expect(MiniScreenBar.reported(display: display, row: row, isHidden: true) == nil)
    }

    @Test("with no bar display there is no bar to report")
    func noDisplayIsNoBar() {
        // Input: no display, as when the lid is closed or the built-in display is mirrored, with the
        // bar not marked hidden. Expected: nil, because a bar needs a display to sit on.
        #expect(MiniScreenBar.reported(display: nil, row: row, isHidden: false) == nil)
    }
}
