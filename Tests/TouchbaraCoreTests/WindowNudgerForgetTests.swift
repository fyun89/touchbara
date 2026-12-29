import CoreGraphics
import Testing

@testable import TouchbaraCore

/// A window's settled size and its refusal belong to the app that owns the window. When that app quits they go
/// with it, so the nudger keeps no record for an app that is gone. The records of other apps are kept.
@Suite("Window nudger: an app's window records are forgotten when the app quits")
struct WindowNudgerForgetTests {
    /// The bar row above a Dock whose top edge is at y 1070, as in WindowNudgerSettledSizeTests.
    static let bar = CGRect(x: 192, y: 1030, width: 1352, height: 40)
    static let mainScreen = CGRect(x: 0, y: 0, width: 1736, height: 1133)
    static let chrome: pid_t = 100
    static let safari: pid_t = 200

    /// A standard window of full screen width, with the given id, owning process, top edge and height.
    static func window(id: Int = 1, process: pid_t, top: CGFloat, height: CGFloat) -> NudgeWindow {
        let frame = CGRect(x: 0, y: top, width: 1736, height: height)
        return NudgeWindow(id: id, frame: frame, isStandard: true, isFullScreen: false, processID: process)
    }

    /// One pass as WindowNudgeService runs it. A frame to apply is taken to have been applied, so the window's
    /// result is that frame. With no frame to apply, the window's size is noted as settled at the bar.
    static func pass(_ window: NudgeWindow, _ nudger: inout WindowNudger) -> CGRect? {
        guard
            let target = nudger.frameToApply(
                for: window, bar: bar, mainScreen: mainScreen, mouseButtonsDown: false)
        else {
            nudger.noteSettled(window, mouseButtonsDown: false, bar: bar)
            return nil
        }
        nudger.recordResult(for: window, bar: bar, actualFrame: target)
        return target
    }

    @Test("forgetting an app drops its settled windows, and other apps' settled windows stay")
    func forgetDropsSettledWindowsOfThatApp() {
        // Input: window 1 of Chrome and window 2 of Safari settle clear of the bar at height 900. Chrome
        // quits. Both windows then move under the bar at height 900. Expected: Chrome's window 1 is shortened
        // to the frame at top 200 with height 830, since no size is left for it, and Safari's window 2 is
        // left alone. Why: a settled size belongs to the app that owns the window, so the moved Chrome
        // window counts as first seen.
        var nudger = WindowNudger()
        let chromeWindow = Self.window(id: 1, process: Self.chrome, top: 25, height: 900)
        let safariWindow = Self.window(id: 2, process: Self.safari, top: 25, height: 900)
        _ = Self.pass(chromeWindow, &nudger)
        _ = Self.pass(safariWindow, &nudger)
        nudger.forget(processID: Self.chrome)
        let chromeMoved = Self.pass(Self.window(id: 1, process: Self.chrome, top: 200, height: 900), &nudger)
        #expect(chromeMoved == CGRect(x: 0, y: 200, width: 1736, height: 830))
        let safariMoved = Self.pass(Self.window(id: 2, process: Self.safari, top: 200, height: 900), &nudger)
        #expect(safariMoved == nil)
    }

    @Test("forgetting an app drops its refusals, and other apps' refusals stay")
    func forgetDropsRefusalsOfThatApp() {
        // Input: window 1 of Chrome and window 2 of Safari are resized into the bar and refuse to shrink, so
        // both are refused. Chrome quits. Expected: only window 2 is still refused. Chrome's window 1 is
        // shortened when it is resized into the bar again, and Safari's window 2 is still left alone. Why: a
        // refusal belongs to the app that owns the window, so it goes with that app.
        var nudger = WindowNudger()
        let overBar = CGRect(x: 0, y: 25, width: 1736, height: 1045)
        let chromeWindow = Self.window(id: 1, process: Self.chrome, top: 25, height: 1045)
        let safariWindow = Self.window(id: 2, process: Self.safari, top: 25, height: 1045)
        nudger.recordResult(for: chromeWindow, bar: Self.bar, actualFrame: overBar)
        nudger.recordResult(for: safariWindow, bar: Self.bar, actualFrame: overBar)
        #expect(nudger.refusedIDs == [1, 2])
        nudger.forget(processID: Self.chrome)
        #expect(nudger.refusedIDs == [2])
        let chromeAgain = nudger.frameToApply(
            for: chromeWindow, bar: Self.bar, mainScreen: Self.mainScreen, mouseButtonsDown: false)
        #expect(chromeAgain == CGRect(x: 0, y: 25, width: 1736, height: 1005))
        let safariAgain = nudger.frameToApply(
            for: safariWindow, bar: Self.bar, mainScreen: Self.mainScreen, mouseButtonsDown: false)
        #expect(safariAgain == nil)
    }
}
