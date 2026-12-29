import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Window nudger")
struct WindowNudgerTests {
    /// The bar row above a Dock whose top edge is at y 1070.
    static let bar = CGRect(x: 192, y: 1030, width: 1352, height: 40)
    static let mainScreen = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    static func window(
        id: Int = 1, frame: CGRect, standard: Bool = true, fullScreen: Bool = false
    ) -> NudgeWindow {
        NudgeWindow(id: id, frame: frame, isStandard: standard, isFullScreen: fullScreen)
    }

    /// A maximised window that ends exactly on the Dock top (y 1070).
    static let maximised = window(frame: CGRect(x: 0, y: 25, width: 1736, height: 1045))

    static func frame(
        for window: NudgeWindow, nudger: WindowNudger = WindowNudger(),
        bar: CGRect = WindowNudgerTests.bar, mainScreen: CGRect = WindowNudgerTests.mainScreen,
        mouseButtonsDown: Bool = false
    ) -> CGRect? {
        nudger.frameToApply(
            for: window, bar: bar, mainScreen: mainScreen, mouseButtonsDown: mouseButtonsDown)
    }

    @Test("a maximised window that ends on the Dock top is shortened to stop above the bar")
    func maximisedWindowStopsAboveBar() {
        let shortened = WindowNudgerTests.frame(for: WindowNudgerTests.maximised)
        #expect(shortened == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }

    @Test("a window that already stops exactly at the bar top is left alone")
    func windowStoppingAtBarTopIsLeftAlone() {
        let stopped = WindowNudgerTests.window(frame: CGRect(x: 0, y: 25, width: 1736, height: 1005))
        #expect(WindowNudgerTests.frame(for: stopped) == nil)
    }

    @Test("a window whose top is already inside the bar is left alone")
    func windowStartingInsideBarIsLeftAlone() {
        let inside = WindowNudgerTests.window(frame: CGRect(x: 0, y: 1040, width: 1736, height: 80))
        #expect(WindowNudgerTests.frame(for: inside) == nil)
    }

    @Test("a window on another display is left alone")
    func windowOffMainScreenIsLeftAlone() {
        let narrowScreen = CGRect(x: 0, y: 0, width: 1000, height: 1133)
        let otherDisplay = WindowNudgerTests.window(frame: CGRect(x: 1100, y: 25, width: 400, height: 1045))
        #expect(WindowNudgerTests.frame(for: otherDisplay, mainScreen: narrowScreen) == nil)
    }

    @Test("a full screen window is left alone")
    func fullScreenWindowIsLeftAlone() {
        let full = WindowNudgerTests.window(
            frame: CGRect(x: 0, y: 0, width: 1736, height: 1133), fullScreen: true)
        #expect(WindowNudgerTests.frame(for: full) == nil)
    }

    @Test("nothing changes while a mouse button is down")
    func mouseDownPausesNudging() {
        let step = WindowNudgerTests.frame(for: WindowNudgerTests.maximised, mouseButtonsDown: true)
        #expect(step == nil)
    }

    @Test("a window that is not a standard window, such as a panel, is left alone")
    func nonStandardWindowIsLeftAlone() {
        let panel = WindowNudgerTests.window(
            frame: CGRect(x: 0, y: 25, width: 1736, height: 1045), standard: false)
        #expect(WindowNudgerTests.frame(for: panel) == nil)
    }

    @Test("a window that sits beside the bar, with no horizontal overlap, is left alone")
    func windowBesideBarIsLeftAlone() {
        let beside = WindowNudgerTests.window(frame: CGRect(x: 1600, y: 25, width: 100, height: 1045))
        #expect(WindowNudgerTests.frame(for: beside) == nil)
    }

    @Test("a window that still overlaps the bar after a shrink attempt is remembered and skipped")
    func refusedWindowIsRemembered() {
        var nudger = WindowNudger()
        let window = WindowNudgerTests.maximised
        nudger.recordResult(for: window, bar: WindowNudgerTests.bar, actualFrame: window.frame)
        #expect(nudger.refusedIDs == [1])
        #expect(WindowNudgerTests.frame(for: window, nudger: nudger) == nil)
    }

    @Test("a window that ends clear of the bar after a shrink is not remembered")
    func shrunkWindowIsNotRemembered() {
        var nudger = WindowNudger()
        let shortened = CGRect(x: 0, y: 25, width: 1736, height: 1005)
        nudger.recordResult(
            for: WindowNudgerTests.maximised, bar: WindowNudgerTests.bar, actualFrame: shortened)
        #expect(nudger.refusedIDs.isEmpty)
    }

    @Test("a remembered refusal is kept even when the window later moves clear of the bar")
    func refusalIsKept() {
        var nudger = WindowNudger(refusedIDs: [1])
        let clear = CGRect(x: 0, y: 25, width: 1736, height: 1005)
        nudger.recordResult(for: WindowNudgerTests.maximised, bar: WindowNudgerTests.bar, actualFrame: clear)
        #expect(nudger.refusedIDs == [1])
    }

    @Test("refusals injected at creation are honoured")
    func injectedRefusalsAreHonoured() {
        let nudger = WindowNudger(refusedIDs: [1])
        #expect(WindowNudgerTests.frame(for: WindowNudgerTests.maximised, nudger: nudger) == nil)
    }

    @Test("a refusal applies only to the window that refused")
    func refusalIsPerWindow() {
        let nudger = WindowNudger(refusedIDs: [1])
        let other = WindowNudgerTests.window(id: 2, frame: CGRect(x: 0, y: 25, width: 1736, height: 1045))
        #expect(
            WindowNudgerTests.frame(for: other, nudger: nudger)
                == CGRect(x: 0, y: 25, width: 1736, height: 1005))
    }
}
