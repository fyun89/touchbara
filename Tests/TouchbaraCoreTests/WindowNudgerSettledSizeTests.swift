import CoreGraphics
import Testing

@testable import TouchbaraCore

/// These tests run the nudger pass after pass, as WindowNudgeService does. A window that was only
/// moved keeps its size and is left alone. A window whose size changed is shortened, and so is a
/// window first seen under the bar. A window first seen clear of the bar during a press is noted at
/// that press, so a drag under the bar from there keeps its size.
@Suite("Window nudger: moved windows are left alone, resized ones are shortened")
struct WindowNudgerSettledSizeTests {
    /// The bar row above a Dock whose top edge is at y 1070, as in WindowNudgerTests.
    static let bar = CGRect(x: 192, y: 1030, width: 1352, height: 40)
    static let mainScreen = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// A standard window of full screen width, with the given id, top edge and height.
    static func window(
        id: Int = 1, top: CGFloat, height: CGFloat, fullScreen: Bool = false
    ) -> NudgeWindow {
        let frame = CGRect(x: 0, y: top, width: 1736, height: height)
        return NudgeWindow(id: id, frame: frame, isStandard: true, isFullScreen: fullScreen)
    }

    /// One pass as WindowNudgeService runs it. A frame to apply is taken to have been applied, so the
    /// window's result is that frame. With no frame to apply, the window's size is noted as settled.
    static func pass(
        _ window: NudgeWindow, _ nudger: inout WindowNudger, mouseButtonsDown: Bool = false
    ) -> CGRect? {
        guard
            let target = nudger.frameToApply(
                for: window, bar: bar, mainScreen: mainScreen, mouseButtonsDown: mouseButtonsDown)
        else {
            nudger.noteSettled(window, mouseButtonsDown: mouseButtonsDown, bar: Self.bar)
            return nil
        }
        nudger.recordResult(for: window, bar: bar, actualFrame: target)
        return target
    }

    @Test("a window only moved down under the bar, with its size unchanged, is left alone")
    func movedWindowIsLeftAlone() {
        // Input: a window settles clear of the bar at top 25, height 900. The same size is then
        // seen at top 200, under the bar, with the mouse up. Expected: nil at both passes.
        // Why: the size did not change, so the window was moved, not resized.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let moved = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(moved == nil)
    }

    @Test("a window moved under the bar stays alone when the user switches to another window and back")
    func movedWindowStaysAloneAfterSwitching() {
        // Input: window 1 settles clear of the bar, then moves under it at the same size. Window 2
        // is focused and settles clear of the bar. Window 1 is focused again, still under the bar.
        // Expected: nil at each pass on window 1. Why: the size remembered for window 1 survives
        // while another window is focused.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let moved = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(moved == nil)
        _ = Self.pass(Self.window(id: 2, top: 25, height: 400), &nudger)
        let back = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(back == nil)
    }

    @Test("a window resized into the bar is shortened to stop above it")
    func resizedWindowIsShortened() {
        // Input: a window settles clear of the bar at height 900, then is resized to height 1045,
        // so that it ends on the Dock top and runs under the bar. Expected: the frame at top 25
        // with height 1005, which stops above the bar. Why: the size changed since it settled.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let resized = Self.pass(Self.window(top: 25, height: 1045), &nudger)
        #expect(resized == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }

    @Test("a window moved under the bar and then maximised is shortened")
    func movedThenMaximisedWindowIsShortened() {
        // Input: a window settles clear of the bar at height 900, moves under the bar at that
        // height and is left alone, then is maximised to top 25 with height 1045. Expected: the
        // frame at top 25 with height 1005. Why: maximising changes the size, so it is a resize.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        _ = Self.pass(Self.window(top: 200, height: 900), &nudger)
        let maximised = Self.pass(Self.window(top: 25, height: 1045), &nudger)
        #expect(maximised == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }

    @Test("a window dragged back up and later resized into the bar is shortened")
    func draggedBackUpThenResizedIsShortened() {
        // Input: a window settles clear of the bar at height 900, moves under it at that height, is
        // dragged back up clear of the bar, and is later resized to height 1045 under the bar.
        // Expected: the frame at top 25 with height 1005. Why: the window settles at every pass, so
        // the size it has when it is back up is the one remembered.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        _ = Self.pass(Self.window(top: 200, height: 900), &nudger)
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let resized = Self.pass(Self.window(top: 25, height: 1045), &nudger)
        #expect(resized == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }

    @Test("a resize seen while the button is down is shortened once the button is up")
    func resizeDuringDragIsShortenedOnRelease() {
        // Input: a window settles clear of the bar at height 900. It is seen at height 1045 with a
        // mouse button down, then at height 1045 with the button up. Expected: nil while the button
        // is down, and the frame at top 25 with height 1005 once it is up. Why: the size seen during
        // the drag is not settled, so the release still shows a change.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let during = Self.pass(Self.window(top: 25, height: 1045), &nudger, mouseButtonsDown: true)
        #expect(during == nil)
        let released = Self.pass(Self.window(top: 25, height: 1045), &nudger)
        #expect(released == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }

    @Test("a window moved under the bar with a button down is left alone once the button is up")
    func movedDuringDragIsLeftAloneOnRelease() {
        // Input: a window settles clear of the bar at height 900. It is seen moved under the bar at
        // height 900 with a mouse button down, then with the button up. Expected: nil both times.
        // Why: the size did not change, so the drag was a move and the window is not shortened.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let during = Self.pass(Self.window(top: 200, height: 900), &nudger, mouseButtonsDown: true)
        #expect(during == nil)
        let released = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(released == nil)
    }

    @Test("a window first seen clear during a press and dragged under the bar is left alone on release")
    func firstSeenClearThenDraggedUnderIsLeftAloneOnRelease() {
        // Input: a window the nudger has never seen is pressed clear of the bar at top 25, height 900. It is
        // dragged under the bar at that height with the button still down, then released there. Expected: nil
        // at each pass. Why: the press noted the window's size while it was clear, so the drag is a move, and
        // a window that was only moved keeps its size.
        var nudger = WindowNudger()
        let pressed = Self.pass(Self.window(top: 25, height: 900), &nudger, mouseButtonsDown: true)
        #expect(pressed == nil)
        let dragged = Self.pass(Self.window(top: 200, height: 900), &nudger, mouseButtonsDown: true)
        #expect(dragged == nil)
        let released = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(released == nil)
    }

    @Test("a window first seen clear while held, then moved under the bar, is left alone on release")
    func firstSeenClearHeldThenMovedIsLeftAloneOnRelease() {
        // Input: a window the nudger has never seen is pressed clear of the bar at top 25, height 900, and
        // held still there. It is then moved under the bar at the same height and released. Expected: nil at
        // each pass. Why: the first pass of the press noted the size, and the later passes with the button
        // down do not replace that note, so the release sees a move.
        var nudger = WindowNudger()
        let pressed = Self.pass(Self.window(top: 25, height: 900), &nudger, mouseButtonsDown: true)
        #expect(pressed == nil)
        let held = Self.pass(Self.window(top: 25, height: 900), &nudger, mouseButtonsDown: true)
        #expect(held == nil)
        let released = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(released == nil)
    }

    @Test("a window first seen already over the bar during a press is shortened on release")
    func firstSeenOverBarDuringPressIsShortenedOnRelease() {
        // Input: a window the nudger has never seen is first seen at top 200, height 900, which reaches past
        // the bar, with a mouse button down. It is released at the same frame. Expected: nil while the button
        // is down, then the frame at top 200 with height 830, which stops at the bar. Why: a window that
        // overlaps the bar is not noted during a press, so its release is its first sight, and it is fitted.
        var nudger = WindowNudger()
        let pressed = Self.pass(Self.window(top: 200, height: 900), &nudger, mouseButtonsDown: true)
        #expect(pressed == nil)
        let released = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(released == CGRect(x: 0, y: 200, width: 1736, height: 830))
    }

    @Test("a window first seen clear while held, then resized into the bar before release, is shortened")
    func firstSeenClearThenResizedIntoBarDuringPressIsShortenedOnRelease() {
        // Input: a window the nudger has never seen is pressed clear of the bar at top 25, height 900. With
        // the button still down it is resized to height 1045, so that it runs under the bar, and it is
        // released at that height. Expected: nil while the button is down, then the frame at top 25 with
        // height 1005. Why: the size noted at the press is 900, so the resize is still a change at the
        // release. A press that changes size is not hidden.
        var nudger = WindowNudger()
        let pressed = Self.pass(Self.window(top: 25, height: 900), &nudger, mouseButtonsDown: true)
        #expect(pressed == nil)
        let resized = Self.pass(Self.window(top: 25, height: 1045), &nudger, mouseButtonsDown: true)
        #expect(resized == nil)
        let released = Self.pass(Self.window(top: 25, height: 1045), &nudger)
        #expect(released == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }

    @Test("a window first seen already in the bar during a press is shortened on release")
    func firstSeenInBarDuringPressIsShortenedOnRelease() {
        // Input: a window the nudger has never seen is first seen at top 25, height 1045, which runs under
        // the bar, with a mouse button down. It is released at the same frame. Expected: nil while the button
        // is down, then the frame at top 25 with height 1005. Why: a window that overlaps the bar is not
        // noted during a press, so its release is its first sight, and it is fitted.
        var nudger = WindowNudger()
        let pressed = Self.pass(Self.window(top: 25, height: 1045), &nudger, mouseButtonsDown: true)
        #expect(pressed == nil)
        let released = Self.pass(Self.window(top: 25, height: 1045), &nudger)
        #expect(released == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }

    @Test("a window resized during a press, then moved under the bar in that press, is shortened on release")
    func resizedThenMovedDuringPressIsShortenedOnRelease() {
        // Input: a window settles clear of the bar at top 25, height 800. With a mouse button down it is
        // resized to height 900, still clear, then moved under the bar at height 900, and it is released
        // there. Expected: nil at the two passes with the button down, then the frame at top 200 with height
        // 830. Why: the size settled before the press stays the note, so the size change made during the
        // press is still seen at the release. A press that changes size is not hidden.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 800), &nudger)
        let resized = Self.pass(Self.window(top: 25, height: 900), &nudger, mouseButtonsDown: true)
        #expect(resized == nil)
        let moved = Self.pass(Self.window(top: 200, height: 900), &nudger, mouseButtonsDown: true)
        #expect(moved == nil)
        let released = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(released == CGRect(x: 0, y: 200, width: 1736, height: 830))
    }

    @Test("a resize to a size clear of the bar is remembered, so a later move is left alone")
    func clearResizeIsRemembered() {
        // Input: a window settles at height 900, is resized to height 800 clear of the bar, then is
        // moved under the bar at height 800. Expected: nil at each pass. Why: every settled size is
        // remembered, not only the sizes that were shortened. Without that, the move would look like
        // a resize away from height 900.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let resizedClear = Self.pass(Self.window(top: 25, height: 800), &nudger)
        #expect(resizedClear == nil)
        let moved = Self.pass(Self.window(top: 400, height: 800), &nudger)
        #expect(moved == nil)
    }

    @Test("leaving full screen restores the size remembered before it, so a moved window stays alone")
    func leavingFullScreenKeepsSettledSize() {
        // Input: a window settles clear of the bar at height 900, moves under the bar at that height,
        // goes full screen, then comes back at the moved frame. Expected: nil at every pass. Why: a
        // full screen size is not noted, so the size from before full screen is still remembered.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        _ = Self.pass(Self.window(top: 200, height: 900), &nudger)
        let during = Self.pass(Self.window(top: 0, height: 1133, fullScreen: true), &nudger)
        #expect(during == nil)
        let back = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(back == nil)
    }

    @Test("a window moved under the bar keeps its settled size after 1000 other windows were seen")
    func movedWindowKeepsSizeAfterManyOtherWindows() {
        // Input: window 1 settles clear of the bar at height 900. Then 1000 other windows settle, each
        // clear of the bar. Window 1 moves under the bar at the same size. Expected: nil. Why: the
        // settled sizes are not capped, so window 1 is still remembered however many windows were
        // seen since it settled.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        for id in 2...1001 {
            _ = Self.pass(Self.window(id: id, top: 25, height: 400), &nudger)
        }
        let moved = Self.pass(Self.window(top: 200, height: 900), &nudger)
        #expect(moved == nil)
    }

    @Test("a window moved under the bar right after it was shortened is left alone")
    func movedAfterShorteningIsLeftAlone() {
        // Input: a window settles clear of the bar at height 900, is resized to height 1045 and shortened
        // to height 1005, then is moved under the bar at height 1005 before the next settled pass.
        // Expected: nil, so nothing is shortened again. Why: the shortened size is the settled size.
        // The move is therefore not taken for a resize.
        var nudger = WindowNudger()
        _ = Self.pass(Self.window(top: 25, height: 900), &nudger)
        let shortened = Self.pass(Self.window(top: 25, height: 1045), &nudger)
        #expect(shortened == CGRect(x: 0, y: 25, width: 1736, height: 1005))
        let moved = Self.pass(Self.window(top: 200, height: 1005), &nudger)
        #expect(moved == nil)
    }
}
