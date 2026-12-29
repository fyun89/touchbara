import CoreGraphics
import Testing

@testable import TouchbaraCore

/// Where the Settings window starts on its first show: centred across the bar's display, in the upper third of it,
/// clear of the menu bar and inside the display.
@Suite("Settings window placement")
struct SettingsWindowPlacementTests {
    /// The built-in display of a MacBook: 1512 by 982 points, its top-left corner at the origin.
    static let builtIn = CGRect(x: 0, y: 0, width: 1512, height: 982)
    /// The size of the Settings window once its tabs are laid out: 760 wide and taller than its content, since the
    /// title bar and the toolbar of the tabs come with it.
    static let window = CGSize(width: 760, height: 308)

    /// Input: the built-in display and the window at its size. Expected: at x 376, the window centred across the
    /// display, and at y 40, the clearance, because the middle of the upper third would leave only 9.67 points above
    /// the window. Why: the room for the menu bar is kept free even when the upper third sits too high, and the
    /// window is centred across a display, not across the whole set of displays.
    @Test("the window is centred on the built-in display and kept clear of the menu bar")
    func centredOnBuiltInWithClearance() {
        let display = SettingsWindowPlacementTests.builtIn
        let frame = SettingsWindowPlacement.frame(size: SettingsWindowPlacementTests.window, on: display)
        #expect(frame == CGRect(x: 376, y: 40, width: 760, height: 308))
    }

    /// Input: a big display, 2880 by 1800 at the origin, and the same window. Expected: at x 1060 and at y 146,
    /// which is the middle of the upper third (300) less half the window (154). Why: with room above, the upper third
    /// places the window at its own middle and neither limit is reached.
    @Test("the window sits in the upper third when the display has room")
    func upperThirdWhenThereIsRoom() {
        let display = CGRect(x: 0, y: 0, width: 2880, height: 1800)
        let frame = SettingsWindowPlacement.frame(size: SettingsWindowPlacementTests.window, on: display)
        #expect(frame == CGRect(x: 1060, y: 146, width: 760, height: 308))
    }

    /// Input: a display that does not start at the origin, to the right of the built-in display at x 1512. Expected:
    /// at x 2412 and at y 86, the same offsets from that display as from one at the origin. Why: the bar's display is
    /// the built-in one, which need not be the display that holds the origin, so the window moves with it.
    @Test("the window follows a display that starts to the right")
    func followsDisplayToTheRight() {
        let display = CGRect(x: 1512, y: 0, width: 2560, height: 1440)
        let frame = SettingsWindowPlacement.frame(size: SettingsWindowPlacementTests.window, on: display)
        #expect(frame == CGRect(x: 2412, y: 86, width: 760, height: 308))
    }

    /// Input: a display above the main display, at y -300 with 1440 points of height. Expected: at x 900 and at
    /// y -214, both the same distance from that display as from one at the origin. Why: a display can sit above the
    /// one that starts at the origin, and its own top-left corner is where the placement starts.
    @Test("the window follows a display that starts above the origin")
    func followsDisplayAboveTheOrigin() {
        let display = CGRect(x: 0, y: -300, width: 2560, height: 1440)
        let frame = SettingsWindowPlacement.frame(size: SettingsWindowPlacementTests.window, on: display)
        #expect(frame == CGRect(x: 900, y: -214, width: 760, height: 308))
    }

    /// Input: a display of 1000 by 400 and a window of 760 by 380, which is taller than the room the display leaves
    /// under the clearance. Expected: at x 120 and at y 40, the clearance. Why: the bottom limit is applied first and
    /// the clearance second, so a window that does not fit sits as high as the clearance allows instead of hanging
    /// over the bottom of the display.
    @Test("a window taller than the display sits at the clearance")
    func tallWindowSitsAtTheClearance() {
        let display = CGRect(x: 0, y: 0, width: 1000, height: 400)
        let frame = SettingsWindowPlacement.frame(size: CGSize(width: 760, height: 380), on: display)
        #expect(frame == CGRect(x: 120, y: 40, width: 760, height: 380))
    }

    /// Input: the built-in display and two sizes, one of them not the window's. Expected: the frame keeps the size it
    /// was given, both times. Why: the caller places the window with the frame size it ends up with, so the rule must
    /// not change the size it was handed.
    @Test("the size given is the size kept")
    func sizeIsKept() {
        for size in [SettingsWindowPlacementTests.window, CGSize(width: 320, height: 900)] {
            let frame = SettingsWindowPlacement.frame(size: size, on: SettingsWindowPlacementTests.builtIn)
            #expect(frame.size == size, "\(size)")
        }
    }

    /// Input: a big display with room above the upper third and the window at its size. Expected: the horizontal
    /// centre of the frame is the middle of the display and its vertical centre is the middle of the upper third,
    /// 300 points below the top of the display. Why: those two centres are the rule itself, and no limit may move the
    /// window off them while it has room.
    @Test("the frame is centred across the display and in the upper third")
    func centresAreTheRule() {
        let display = CGRect(x: 0, y: 0, width: 2880, height: 1800)
        let frame = SettingsWindowPlacement.frame(size: SettingsWindowPlacementTests.window, on: display)
        #expect(frame.midX == display.midX)
        #expect(frame.midY == display.minY + display.height / 6)
    }

    /// Input: the clearance itself. Expected: 40 points. Why: the menu bar of a Mac is about that tall, so a window
    /// that close to the top of its display would sit under the bar.
    @Test("the room kept for the menu bar is 40 points")
    func clearanceIsFortyPoints() {
        #expect(SettingsWindowPlacement.topClearance == 40)
    }
}
