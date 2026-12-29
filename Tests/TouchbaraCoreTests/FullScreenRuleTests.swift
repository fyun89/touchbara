import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Full screen rule")
struct FullScreenRuleTests {
    /// The main display in top-left global coordinates: 1728 by 1117 points, with its top edge at 0.
    static let display = CGRect(x: 0, y: 0, width: 1728, height: 1117)
    /// The process that runs Touchbara. Its own windows never count.
    static let ownPID: pid_t = 4000
    /// Another app's process.
    static let otherPID: pid_t = 100
    /// A maximised window: it starts 25 points down, under the menu bar, and ends 50 points above the bottom,
    /// over the Dock.
    static let maximised = CGRect(x: 0, y: 25, width: 1728, height: 1042)

    static func window(
        pid: pid_t = FullScreenRuleTests.otherPID, layer: Int = 0, bounds: CGRect
    ) -> OnScreenWindow {
        OnScreenWindow(ownerPID: pid, layer: layer, bounds: bounds)
    }

    static func covers(_ windows: [OnScreenWindow]) -> Bool {
        FullScreenRule.coversDisplay(
            FullScreenRuleTests.display, windows: windows, ownPID: FullScreenRuleTests.ownPID)
    }

    @Test("a window of another app that covers the whole main display counts as full screen")
    func fullScreenWindowCounts() {
        // Input: one normal-level window of another process with exactly the display's bounds. Expected: true. A native
        // full screen app, and a browser or player window that fills the display, both look like this.
        let full = FullScreenRuleTests.window(bounds: FullScreenRuleTests.display)
        #expect(FullScreenRuleTests.covers([full]))
    }

    @Test("a window within one point of every display edge still counts")
    func roundingIsTolerated() {
        // Input: a window that starts 0.5 point inside the left and top edges and stops 0.5 point short of the right
        // and bottom edges. Expected: true.
        let nearlyFull = FullScreenRuleTests.window(
            bounds: CGRect(x: 0.5, y: 0.5, width: 1727, height: 1116.5))
        #expect(FullScreenRuleTests.covers([nearlyFull]))
    }

    @Test("a maximised window that ends above the Dock does not count")
    func windowEndingAboveTheDockDoesNotCount() {
        // Input: a window that starts at the top edge but stops 70 points above the bottom edge. Expected: false,
        // because the bottom edge is not reached.
        let aboveDock = FullScreenRuleTests.window(bounds: CGRect(x: 0, y: 0, width: 1728, height: 1047))
        #expect(!FullScreenRuleTests.covers([aboveDock]))
    }

    @Test("a window that reaches the bottom edge but starts below the menu bar does not count")
    func windowStartingBelowTheMenuBarDoesNotCount() {
        // Input: a maximised window whose top sits 25 points down, with the Dock hidden so the bottom edge is reached.
        // Expected: false. Full screen windows start at the top edge, which covers the menu bar.
        let belowMenuBar = FullScreenRuleTests.window(bounds: CGRect(x: 0, y: 25, width: 1728, height: 1092))
        #expect(!FullScreenRuleTests.covers([belowMenuBar]))
    }

    @Test("a maximised window does not count")
    func maximisedWindowDoesNotCount() {
        // Input: the maximised window above the Dock. Expected: false.
        let maximisedWindow = FullScreenRuleTests.window(bounds: FullScreenRuleTests.maximised)
        #expect(!FullScreenRuleTests.covers([maximisedWindow]))
    }

    @Test("a window above the normal level does not count, even when it covers the display")
    func higherLevelWindowDoesNotCount() {
        // Input: a full display window at level 25, the level of the menu bar's own windows. Expected: false.
        let menuLevel = FullScreenRuleTests.window(layer: 25, bounds: FullScreenRuleTests.display)
        #expect(!FullScreenRuleTests.covers([menuLevel]))
    }

    @Test("a window at the desktop level does not count, even when it covers the display")
    func desktopLevelWindowDoesNotCount() {
        // Input: a full display window at the desktop level, the level the wallpaper is drawn at. Expected: false,
        // because only the normal level counts.
        let desktopLevel = Int(CGWindowLevelForKey(.desktopWindow))
        let desktop = FullScreenRuleTests.window(layer: desktopLevel, bounds: FullScreenRuleTests.display)
        #expect(!FullScreenRuleTests.covers([desktop]))
    }

    @Test("Touchbara's own windows never count")
    func ownWindowDoesNotCount() {
        // Input: a full display window owned by the Touchbara process. Expected: false, so the bar never hides for
        // its own panel.
        let own = FullScreenRuleTests.window(
            pid: FullScreenRuleTests.ownPID, bounds: FullScreenRuleTests.display)
        #expect(!FullScreenRuleTests.covers([own]))
    }

    @Test("a window that covers another display does not count")
    func windowOnAnotherDisplayDoesNotCount() {
        // Input: a 1920 by 1117 window to the right of the main display and one to the left of it, both as tall as
        // the display. Expected: false for both. Each fails only the left and right edge clause: the right one starts
        // past the display's left edge, and the left one stops short of its right edge.
        let rightOfMain = FullScreenRuleTests.window(bounds: CGRect(x: 1728, y: 0, width: 1920, height: 1117))
        let leftOfMain = FullScreenRuleTests.window(bounds: CGRect(x: -1920, y: 0, width: 1920, height: 1117))
        #expect(!FullScreenRuleTests.covers([rightOfMain]))
        #expect(!FullScreenRuleTests.covers([leftOfMain]))
    }

    @Test("an empty window list means no full screen window")
    func emptyListDoesNotCount() {
        // Input: no windows. Expected: false.
        #expect(!FullScreenRuleTests.covers([]))
    }

    @Test("one covering window among ordinary ones is enough")
    func oneCoveringWindowIsEnough() {
        // Input: a maximised window and a full display window, both of another app. Expected: true, because one
        // covering window is enough to hide the bar.
        let windows = [
            FullScreenRuleTests.window(bounds: FullScreenRuleTests.maximised),
            FullScreenRuleTests.window(bounds: FullScreenRuleTests.display)
        ]
        #expect(FullScreenRuleTests.covers(windows))
    }
}
