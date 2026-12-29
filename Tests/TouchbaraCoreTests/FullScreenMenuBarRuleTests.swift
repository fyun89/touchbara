import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Full screen rule: the menu bar window signal")
struct FullScreenMenuBarRuleTests {
    /// The main display as the window list measured it: 1736 by 1133 points, with its top edge at 0.
    static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)
    /// The process that runs Touchbara. Its own windows never count.
    static let ownPID: pid_t = 4000
    /// The browser's process.
    static let browserPID: pid_t = 1643
    /// The browser window in true full screen, as measured: it starts 45 points down and reaches the bottom edge.
    static let fullScreenBrowser = CGRect(x: 0, y: 45, width: 1736, height: 1088)
    /// The menu bar's windows at the top of the display: 45 points tall.
    static let menuBarBounds = CGRect(x: 0, y: 0, width: 1736, height: 45)
    /// The menu bar window at the status level (layer 25), owned by MenuBarAgent. The full screen sample has it.
    static let menuBarWindow = OnScreenWindow(
        ownerPID: 809, ownerName: "MenuBarAgent", layer: 25, bounds: menuBarBounds)

    static func window(
        pid: pid_t = FullScreenMenuBarRuleTests.browserPID, owner: String? = "Google Chrome",
        layer: Int = 0, bounds: CGRect
    ) -> OnScreenWindow {
        OnScreenWindow(ownerPID: pid, ownerName: owner, layer: layer, bounds: bounds)
    }

    static func covers(_ windows: [OnScreenWindow]) -> Bool {
        FullScreenRule.coversBelowMenuBar(
            FullScreenMenuBarRuleTests.display, windows: windows, ownPID: FullScreenMenuBarRuleTests.ownPID)
    }

    @Test("the browser in true full screen counts when the menu bar window is on screen")
    func fullScreenBrowserWithMenuBarWindowCounts() {
        // Input: the MenuBarAgent window at layer 25 covering the top 45 points, and a browser window at layer 0 that
        // starts 45 points down and reaches the bottom edge. This is the measured full screen sample. Expected: true.
        let browser = FullScreenMenuBarRuleTests.window(bounds: FullScreenMenuBarRuleTests.fullScreenBrowser)
        #expect(FullScreenMenuBarRuleTests.covers([FullScreenMenuBarRuleTests.menuBarWindow, browser]))
    }

    @Test("a zoomed browser with the same geometry keeps the bar when no layer 25 window is on screen")
    func zoomedBrowserKeepsTheBar() {
        // Input: the same browser window at the same geometry, next to the menu bar's normal windows only: the window
        // server's and MenuBarAgent's windows at layer 24, both covering the top 45 points. No window is at layer 25.
        // Expected: false, so the bar stays. This is the measured zoomed sample.
        let browser = FullScreenMenuBarRuleTests.window(bounds: FullScreenMenuBarRuleTests.fullScreenBrowser)
        let windowServer = FullScreenMenuBarRuleTests.window(
            pid: 434, owner: "Window Server", layer: 24, bounds: FullScreenMenuBarRuleTests.menuBarBounds)
        let menuBarNormal = FullScreenMenuBarRuleTests.window(
            pid: 809, owner: "MenuBarAgent", layer: 24, bounds: FullScreenMenuBarRuleTests.menuBarBounds)
        #expect(!FullScreenMenuBarRuleTests.covers([browser, windowServer, menuBarNormal]))
    }

    @Test("a status-level window owned by another app does not count as the menu bar window")
    func otherOwnersStatusWindowDoesNotCount() {
        // Input: a layer 25 window at the top edge owned by "Some Utility", and the browser in full screen. Expected:
        // false, because only MenuBarAgent's window is the menu bar.
        let utility = FullScreenMenuBarRuleTests.window(
            pid: 555, owner: "Some Utility", layer: 25, bounds: FullScreenMenuBarRuleTests.menuBarBounds)
        let browser = FullScreenMenuBarRuleTests.window(bounds: FullScreenMenuBarRuleTests.fullScreenBrowser)
        #expect(!FullScreenMenuBarRuleTests.covers([utility, browser]))
    }

    @Test("a MenuBarAgent window at layer 25 that is not at the top edge does not count")
    func menuBarWindowNotAtTheTopDoesNotCount() {
        // Input: a MenuBarAgent window at layer 25 that starts 500 points down, and the browser in full screen.
        // Expected: false, because the menu bar sits at the top edge.
        let lowWindow = FullScreenMenuBarRuleTests.window(
            pid: 809, owner: "MenuBarAgent", layer: 25, bounds: CGRect(x: 0, y: 500, width: 1736, height: 45))
        let browser = FullScreenMenuBarRuleTests.window(bounds: FullScreenMenuBarRuleTests.fullScreenBrowser)
        #expect(!FullScreenMenuBarRuleTests.covers([lowWindow, browser]))
    }

    @Test("a browser window that starts within one point of the menu bar's bottom edge still counts")
    func roundingBelowTheMenuBarIsTolerated() {
        // Input: the menu bar window and a browser window that starts 44.5 points down, reaching the bottom edge.
        // Expected: true, because the edge tolerance is one point.
        let nearlyBelow = CGRect(x: 0, y: 44.5, width: 1736, height: 1088.5)
        let browser = FullScreenMenuBarRuleTests.window(bounds: nearlyBelow)
        #expect(FullScreenMenuBarRuleTests.covers([FullScreenMenuBarRuleTests.menuBarWindow, browser]))
    }

    @Test("a browser window that starts above the menu bar's bottom edge does not count")
    func windowStartingAboveTheMenuBarDoesNotCount() {
        // Input: the menu bar window and a browser window that starts 25 points down and reaches the bottom edge.
        // Expected: false, because the window starts under the menu bar's top part, not below its bottom edge.
        let high = CGRect(x: 0, y: 25, width: 1736, height: 1108)
        let browser = FullScreenMenuBarRuleTests.window(bounds: high)
        #expect(!FullScreenMenuBarRuleTests.covers([FullScreenMenuBarRuleTests.menuBarWindow, browser]))
    }

    @Test("a browser window that stops above the Dock does not count")
    func windowStoppingAboveTheDockDoesNotCount() {
        // Input: the menu bar window and a maximised browser window that stops 90 points above the bottom edge.
        // Expected: false, because the bottom edge is not reached.
        let maximised = CGRect(x: 0, y: 45, width: 1736, height: 1043)
        let browser = FullScreenMenuBarRuleTests.window(bounds: maximised)
        #expect(!FullScreenMenuBarRuleTests.covers([FullScreenMenuBarRuleTests.menuBarWindow, browser]))
    }

    @Test("a browser window that does not span the display width does not count")
    func narrowWindowDoesNotCount() {
        // Input: the menu bar window and a browser window that starts 50 points in from the left edge. Expected: false.
        let narrow = CGRect(x: 50, y: 45, width: 1167, height: 1088)
        let browser = FullScreenMenuBarRuleTests.window(bounds: narrow)
        #expect(!FullScreenMenuBarRuleTests.covers([FullScreenMenuBarRuleTests.menuBarWindow, browser]))
    }

    @Test("Touchbara's own windows never count, even when they fit the rule")
    func ownWindowDoesNotCount() {
        // Input: the menu bar window and a full screen window owned by the Touchbara process. Expected: false.
        let own = FullScreenMenuBarRuleTests.window(
            pid: FullScreenMenuBarRuleTests.ownPID, owner: "Touchbara",
            bounds: FullScreenMenuBarRuleTests.fullScreenBrowser)
        #expect(!FullScreenMenuBarRuleTests.covers([FullScreenMenuBarRuleTests.menuBarWindow, own]))
    }

    @Test("a browser window above the normal level does not count")
    func higherLevelWindowDoesNotCount() {
        // Input: the menu bar window and a browser window at layer 3, the floating level. Expected: false, because only
        // the normal level counts.
        let floating = FullScreenMenuBarRuleTests.window(
            layer: 3, bounds: FullScreenMenuBarRuleTests.fullScreenBrowser)
        #expect(!FullScreenMenuBarRuleTests.covers([FullScreenMenuBarRuleTests.menuBarWindow, floating]))
    }

    @Test("a menu bar window on a display beside the main one does not count for the main display")
    func menuBarWindowOfAnotherDisplayDoesNotCount() {
        // Input: a MenuBarAgent window at layer 25 at the top of a display to the left of the main display (x -1920 to 0),
        // and a zoomed browser on the main display with the full screen geometry but no menu bar window of its own.
        // Expected: false, because that menu bar window is not on the main display, so the main display's bar stays.
        let leftMenuBar = FullScreenMenuBarRuleTests.window(
            pid: 809, owner: "MenuBarAgent", layer: 25,
            bounds: CGRect(x: -1920, y: 0, width: 1920, height: 45))
        let browser = FullScreenMenuBarRuleTests.window(bounds: FullScreenMenuBarRuleTests.fullScreenBrowser)
        #expect(!FullScreenMenuBarRuleTests.covers([leftMenuBar, browser]))
    }

    @Test("an empty window list has no menu bar window, so nothing counts")
    func emptyListDoesNotCount() {
        // Input: no windows. Expected: false.
        #expect(!FullScreenMenuBarRuleTests.covers([]))
    }
}
