import CoreGraphics
import Testing

@testable import TouchbaraCore

/// A bar whose top edge rises over a window shortens the window to the new top, once no button is down and
/// the window is focused. A bar that still clears the window, a bar that falls, a bar top that moves half a
/// point or less, and a width change leave it alone, and so does a move with the bar unchanged. These tests
/// run the nudger pass after pass, each with the bar of that pass, as WindowNudgeService does.
@Suite("Window nudger: a bar that rises over a window shortens it, other bar changes and moves do not")
struct WindowNudgerBarChangeTests {
    static let mainScreen = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// The bar row, 40 points tall, at the given top edge and width. The default top edge is 1030, above a
    /// Dock whose top edge is at 1070, as in WindowNudgerTests.
    static func barRow(top: CGFloat = 1030, width: CGFloat = 1352) -> CGRect {
        CGRect(x: 192, y: top, width: width, height: 40)
    }

    /// A standard window of full screen width, with the given id, top edge and height.
    static func window(id: Int = 1, top: CGFloat, height: CGFloat) -> NudgeWindow {
        NudgeWindow(
            id: id, frame: CGRect(x: 0, y: top, width: 1736, height: height), isStandard: true,
            isFullScreen: false)
    }

    /// One pass as WindowNudgeService runs it, with `bar` as the bar of this pass. A frame to apply is taken
    /// to have been applied, so the window's result is that frame. With no frame to apply, the window is noted
    /// as settled at this bar.
    static func pass(
        _ window: NudgeWindow, bar: CGRect, _ nudger: inout WindowNudger, mouseButtonsDown: Bool = false
    ) -> CGRect? {
        guard
            let target = nudger.frameToApply(
                for: window, bar: bar, mainScreen: mainScreen, mouseButtonsDown: mouseButtonsDown)
        else {
            nudger.noteSettled(window, mouseButtonsDown: mouseButtonsDown, bar: bar)
            return nil
        }
        nudger.recordResult(for: window, bar: bar, actualFrame: target)
        return target
    }

    @Test("a window that was never moved is shortened when the bar rises over it")
    func barRisingOverUnmovedWindowShortensIt() {
        // Input: a window clear of the bar at top 25, height 900 (bottom 925), settles at bar top 1030. The bar
        // then rises to top 900, which the window reaches. The window's size is unchanged.
        // Expected: the frame at top 25 with height 875, which stops at the new bar top 900.
        // Why: the bar's top edge moved up over the window, which is a bar change.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        let risen = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(top: 900), &nudger)
        #expect(risen == CGRect(x: 0, y: 25, width: 1736, height: 875))
    }

    @Test("a window moved under the bar is shortened when the bar rises further over it")
    func barRisingOverMovedWindowShortensIt() {
        // Input: a window settles clear of the bar at top 25, height 900. It is moved under the bar at bar top
        // 1030 with the same size, and is left alone. The bar then rises to top 1000.
        // Expected: nil for the move, then the frame at top 200 with height 800, which stops at the bar top 1000.
        // Why: the move was left alone, but the bar's rise over the window afterwards is a bar change.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        let moved = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(), &nudger)
        #expect(moved == nil)
        let risen = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(top: 1000), &nudger)
        #expect(risen == CGRect(x: 0, y: 200, width: 1736, height: 800))
    }

    @Test("a window already shortened to the bar is shortened again when the bar rises further")
    func barRisingOverShortenedWindowShortensItAgain() {
        // Input: a window of height 1045 under the bar at top 1030 is shortened to height 1005. The bar then
        // rises to top 1000, which the shortened window still reaches.
        // Expected: the frame at top 25 with height 1005 first, then the frame at top 25 with height 975.
        // Why: the shortened window settled at the old bar top, so the rise is a bar change even though the
        // size has not changed.
        var nudger = WindowNudger()
        let shortened = Self.pass(Self.window(top: 25, height: 1045), bar: Self.barRow(), &nudger)
        #expect(shortened == CGRect(x: 0, y: 25, width: 1736, height: 1005))
        let risen = Self.pass(Self.window(top: 25, height: 1005), bar: Self.barRow(top: 1000), &nudger)
        #expect(risen == CGRect(x: 0, y: 25, width: 1736, height: 975))
    }

    @Test("a bar that rises but still clears the window is noted, so a move under it is left alone")
    func clearBarChangeThenMoveUnderIsLeftAlone() {
        // Input: a window clear of the bar at top 25, height 900 (bottom 925). The bar rises to top 950, which
        // still clears it, so the window is noted at bar top 950. It is then moved under the bar at the same size.
        // Expected: nil at both passes. Why: the bar change was noted while the window was clear, so the move is
        // not taken for a rise.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        let cleared = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(top: 950), &nudger)
        #expect(cleared == nil)
        let moved = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(top: 950), &nudger)
        #expect(moved == nil)
    }

    @Test("a bar top that moves half a point or less is not a bar change, so a window under it is left alone")
    func halfPointBarMoveIsNotABarChange() {
        // Input: a window moved under the bar at top 1030 with the same size, then the bar top moves up to 1029.5.
        // Expected: nil. Why: a bar change must be more than 0.5 point, so rounding cannot shorten a window.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        _ = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(), &nudger)
        let rounded = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(top: 1029.5), &nudger)
        #expect(rounded == nil)
    }

    @Test("a bar top that moves more than half a point up over a window shortens it")
    func moreThanHalfPointBarRiseShortensIt() {
        // Input: a window moved under the bar at top 1030 with the same size, then the bar top moves up to 1029.25.
        // Expected: the frame at top 200 with height 829.25, which stops at the new bar top. Why: 0.75 point is
        // more than 0.5 point, so it is a bar change.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        _ = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(), &nudger)
        let risen = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(top: 1029.25), &nudger)
        #expect(risen == CGRect(x: 0, y: 200, width: 1736, height: 829.25))
    }

    @Test("a bar top that falls over a window does not shorten it")
    func barFallingOverWindowIsLeftAlone() {
        // Input: a window moved under the bar at top 1030 with the same size, then the bar falls to top 1060,
        // still over the window. Expected: nil. Why: only a rise over a window is a bar change that shortens it.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        _ = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(), &nudger)
        let fallen = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(top: 1060), &nudger)
        #expect(fallen == nil)
    }

    @Test("a width change alone is not a bar change, so a window under the bar is left alone")
    func widthChangeAloneIsNotABarChange() {
        // Input: a window moved under the bar at top 1030 with the same size, then the bar keeps its top edge
        // and narrows to 800 points, still over the window. Expected: nil. Why: only the top edge decides a bar
        // change.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        _ = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(), &nudger)
        let narrowed = Self.pass(Self.window(top: 200, height: 900), bar: Self.barRow(width: 800), &nudger)
        #expect(narrowed == nil)
    }

    @Test("a bar rise seen with a mouse button down shortens the window once the button is up")
    func barRiseDuringPressIsShortenedOnRelease() {
        // Input: a window settles clear of the bar at top 1030. The bar rises to top 900, which the window
        // reaches, while a mouse button is down. The button is then up at the same bar.
        // Expected: nil while the button is down, then the frame at top 25 with height 875 once it is up.
        // Why: nothing changes during a press, and the press did not settle the window, so the rise is seen on
        // release.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        let during = Self.pass(
            Self.window(top: 25, height: 900), bar: Self.barRow(top: 900), &nudger, mouseButtonsDown: true)
        #expect(during == nil)
        let released = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(top: 900), &nudger)
        #expect(released == CGRect(x: 0, y: 25, width: 1736, height: 875))
    }

    @Test("a window refused earlier stays refused when the bar rises over it")
    func refusedWindowStaysRefusedWhenBarRises() {
        // Input: a window of height 1045 under the bar at top 1030 refuses to shrink, so it is remembered as
        // refused. The bar then rises to top 1000.
        // Expected: the window is still refused, and nil. Why: a refused window stays refused whatever the bar
        // does.
        var nudger = WindowNudger()
        let window = Self.window(top: 25, height: 1045)
        nudger.recordResult(for: window, bar: Self.barRow(), actualFrame: window.frame)
        #expect(nudger.refusedIDs == [1])
        let again = Self.pass(window, bar: Self.barRow(top: 1000), &nudger)
        #expect(again == nil)
    }

    @Test("a window shortened by a bar rise is left alone when it is moved under the new bar")
    func movedUnderNewBarAfterBarRiseShorteningIsLeftAlone() {
        // Input: a window clear of the bar at top 25, height 900 settles at bar top 1030. The bar rises to top
        // 900, which shortens the window to height 875. The window is then moved under the bar at top 200, same
        // size. Expected: the shortened frame at top 25 with height 875, then nil. Why: the shortened size is
        // settled at the new bar top, so the move is not taken for a change.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        let shortened = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(top: 900), &nudger)
        #expect(shortened == CGRect(x: 0, y: 25, width: 1736, height: 875))
        let moved = Self.pass(Self.window(top: 200, height: 875), bar: Self.barRow(top: 900), &nudger)
        #expect(moved == nil)
    }

    @Test("a bar rise while another window is focused shortens the window once it is focused again")
    func barRiseWhileAnotherWindowIsFocusedIsSeenOnReturn() {
        // Input: window 1 settles clear of the bar at top 1030. The bar then rises to top 900 while window 2 is
        // focused; window 2 is clear and settles at that bar. Window 1 is focused again at the same frame.
        // Expected: the frame at top 25 with height 875 on that return. Why: the rise is measured from the bar
        // that window 1 last settled at, so the time spent on another window does not hide it.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(), &nudger)
        _ = Self.pass(Self.window(id: 2, top: 25, height: 400), bar: Self.barRow(top: 900), &nudger)
        let back = Self.pass(Self.window(top: 25, height: 900), bar: Self.barRow(top: 900), &nudger)
        #expect(back == CGRect(x: 0, y: 25, width: 1736, height: 875))
    }

    @Test("a window beside the bar, with no horizontal overlap, is left alone when the bar rises")
    func windowBesideBarIsLeftAloneWhenBarRises() {
        // Input: a window at x 1600, width 100, top 25, height 900 is clear of the bar at top 1030. The bar then
        // rises to top 900, so the window's height range reaches the bar's.
        // Expected: nil at both passes. Why: with no horizontal overlap the bar does not reach the window.
        var nudger = WindowNudger()
        let beside = NudgeWindow(
            id: 1, frame: CGRect(x: 1600, y: 25, width: 100, height: 900), isStandard: true,
            isFullScreen: false)
        _ = Self.pass(beside, bar: Self.barRow(), &nudger)
        let risen = Self.pass(beside, bar: Self.barRow(top: 900), &nudger)
        #expect(risen == nil)
    }
}
