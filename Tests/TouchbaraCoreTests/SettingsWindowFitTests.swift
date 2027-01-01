import CoreGraphics
import Testing

@testable import TouchbaraCore

/// How tall the General tab's Settings window is on a screen: the tab's own height when the window fits the screen's
/// visible height, and otherwise the room the screen leaves under the title bar and toolbar, with the tab scrolling the
/// rest. The window's frame is placed inside the visible frame of its screen.
@Suite("Settings window fit: the General window on a screen shorter than its tab")
struct SettingsWindowFitTests {
    /// The height of the General tab's content, as the tab states it.
    static let tabHeight: CGFloat = 751
    /// The title bar and toolbar above the content of the window, measured as the frame's height less the content.
    static let chrome: CGFloat = 88
    /// The short screen the owner's case names: 1147 by 745 points, with its visible frame at the origin.
    static let shortScreen = CGRect(x: 0, y: 0, width: 1147, height: 745)
    /// A tall screen: the visible frame of a 1736 by 1133 point display with the menu bar and the Dock taken out.
    static let tallScreen = CGRect(x: 0, y: 40, width: 1736, height: 1053)

    /// Input: the General tab at 751 points, the chrome at 88, and the short screen's visible height of 745. Expected:
    /// 657 points of content, which is the screen less the chrome, so the window is exactly as tall as the screen and
    /// the tab scrolls the last 94 points. Why: the window with its chrome is 839 points, 94 more than the screen has.
    @Test("on the 1147 by 745 screen the General content is the screen less the chrome")
    func contentFitsTheShortScreen() {
        let content = SettingsWindowFit.contentHeight(
            tabHeight: Self.tabHeight, chromeHeight: Self.chrome,
            visibleScreenHeight: Self.shortScreen.height)
        #expect(content == 657)
    }

    /// Input: the same tab and chrome on a tall screen with 1053 points visible. Expected: 751 points, the tab's own
    /// height. Why: on a taller screen nothing changes, so the tab keeps the height it has always had, with no scroll.
    @Test("on a tall screen the General content keeps the tab's own height")
    func contentKeepsTheTabOnATallScreen() {
        let content = SettingsWindowFit.contentHeight(
            tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visibleScreenHeight: Self.tallScreen.height)
        #expect(content == Self.tabHeight)
    }

    /// Input: a screen whose visible height is exactly the window, 751 plus 88, which is 839. Expected: 751, the whole
    /// tab. Why: a window that fits to the point keeps the whole tab, and the rule only gives up what does not fit.
    @Test("a screen exactly as tall as the window keeps the whole tab")
    func exactFitKeepsTheWholeTab() {
        let content = SettingsWindowFit.contentHeight(
            tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visibleScreenHeight: 839)
        #expect(content == Self.tabHeight)
    }

    /// Input: a screen one point shorter than the window, with 838 points visible. Expected: 750 points. Why: the rule
    /// gives up exactly the points that do not fit, so the window never sticks out by even one point.
    @Test("a screen one point shorter than the window gives up one point of content")
    func onePointShortGivesUpOnePoint() {
        let content = SettingsWindowFit.contentHeight(
            tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visibleScreenHeight: 838)
        #expect(content == 750)
    }

    /// Input: a screen with 60 points visible, which is less than the chrome alone. Expected: 0 points of content,
    /// never a negative height. Why: a window cannot be shorter than its chrome, so the content stops at nothing.
    @Test("a screen shorter than the chrome leaves no content height, never a negative one")
    func noNegativeContentHeight() {
        let content = SettingsWindowFit.contentHeight(
            tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visibleScreenHeight: 60)
        #expect(content == 0)
    }

    /// Input: a tab of 400 points on the short screen, which has 657 points of room. Expected: 400 points. Why: a tab
    /// that fits the room is never shrunk, so a shorter tab keeps its height on a short screen too.
    @Test("a tab shorter than the room on a short screen keeps its own height")
    func shorterTabIsNotShrunk() {
        let content = SettingsWindowFit.contentHeight(
            tabHeight: 400, chromeHeight: Self.chrome, visibleScreenHeight: Self.shortScreen.height)
        #expect(content == 400)
    }

    /// Input: a window with no chrome on the short screen, so that the whole 745 points are room. Expected: 745
    /// points, the screen's visible height. Why: the chrome is taken away from the room, and with none the room is the
    /// whole visible height.
    @Test("with no chrome the room is the whole visible height")
    func chromeIsTakenFromTheRoom() {
        let content = SettingsWindowFit.contentHeight(
            tabHeight: Self.tabHeight, chromeHeight: 0, visibleScreenHeight: Self.shortScreen.height)
        #expect(content == Self.shortScreen.height)
    }

    /// Input: the window 839 points tall, with its bottom 346 points below the short screen's bottom edge. That is
    /// where a window lands when a taller tab grows it with its top kept. Expected: the frame is 745 points tall and
    /// sits on the visible frame, from y 0 to y 745, at the same x and width. Why: the window fits the screen and keeps
    /// its horizontal place, and its top stays inside the screen.
    @Test("a window that hangs below the short screen is moved up onto it and shrunk to fit")
    func hangingWindowIsFittedOntoTheShortScreen() {
        let window = CGRect(x: 219, y: -346, width: 760, height: 839)
        let fitted = SettingsWindowFit.frame(
            of: window, tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visible: Self.shortScreen)
        #expect(fitted == CGRect(x: 219, y: 0, width: 760, height: 745))
    }

    /// Input: a window 839 points tall whose top edge is at 1739, which is 646 points above the visible top of a tall
    /// screen, at 1093. Expected: the same frame, with no move. Why: a taller screen changes nothing, so a window on it
    /// keeps the place it has, as it did before the fit.
    @Test("on a tall screen a window above the visible top is left where it is")
    func windowAboveTheTallScreenIsLeftAlone() {
        let window = CGRect(x: 120, y: 900, width: 760, height: 839)
        let fitted = SettingsWindowFit.frame(
            of: window, tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visible: Self.tallScreen)
        #expect(fitted == window)
    }

    /// Input: a window 839 points tall whose top edge is at 1739, which is 994 points above the top of the 745 point
    /// screen. Expected: the window comes down onto the screen, its top on the screen's top and its bottom on the
    /// screen's bottom, 745 points tall at x 120. Why: a short screen holds the window inside it, so a window is never
    /// left above the screen.
    @Test("on a short screen a window above the top is brought down onto the screen")
    func windowAboveTheShortScreenComesDown() {
        let window = CGRect(x: 120, y: 900, width: 760, height: 839)
        let fitted = SettingsWindowFit.frame(
            of: window, tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visible: Self.shortScreen)
        #expect(fitted == CGRect(x: 120, y: 0, width: 760, height: 745))
    }

    /// Input: a window that is already inside the tall screen at its full 839 points. Expected: the same frame, with no
    /// move and no resize. Why: a window that fits where it is stays where it is, so a tall screen changes nothing.
    @Test("a window that already fits a tall screen is left where it is")
    func fittingWindowIsUnchanged() {
        let window = CGRect(x: 219, y: 40, width: 760, height: 839)
        let fitted = SettingsWindowFit.frame(
            of: window, tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visible: Self.tallScreen)
        #expect(fitted == window)
    }

    /// Input: a window left at the 745 points of the short screen, with its top 1000 points up, on a tall screen that
    /// has room for the full 839 points. Expected: the window grows to 839 points from its top edge, so its top stays
    /// at 1000 and its bottom moves down to 161. Why: the fit follows the screen both ways, and on a taller screen the
    /// window keeps its top edge, as AppKit sizes a tab that is not fitted.
    @Test("a window fitted to a short screen grows back on a tall one, from its top edge")
    func windowGrowsBackOnATallScreen() {
        let window = CGRect(x: 219, y: 255, width: 760, height: 745)
        let fitted = SettingsWindowFit.frame(
            of: window, tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visible: Self.tallScreen)
        #expect(fitted == CGRect(x: 219, y: 161, width: 760, height: 839))
    }

    /// Input: a window on the short screen, with its top inside the screen and its bottom below it. Expected: the frame
    /// keeps its width and its horizontal place, and its height is the content plus the chrome. Why: the fit only
    /// changes the height and the vertical place, so the window keeps the width and place it was given.
    @Test("the fit keeps the width and the horizontal place of the window")
    func fitKeepsWidthAndHorizontalPlace() {
        let window = CGRect(x: 412, y: -300, width: 760, height: 839)
        let fitted = SettingsWindowFit.frame(
            of: window, tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visible: Self.shortScreen)
        #expect(fitted.minX == window.minX)
        #expect(fitted.width == window.width)
        #expect(fitted.height == Self.chrome + 657)
    }

    /// Input: the short screen and the General tab's window. Expected: the window's frame height less the chrome is the
    /// content height the rule gives. Why: the probe and the window read the same two numbers, so they must agree on
    /// what the content of the window is.
    @Test("the frame height less the chrome is the content height the rule gives")
    func frameAndContentAgree() {
        let window = CGRect(x: 219, y: 40, width: 760, height: 839)
        let fitted = SettingsWindowFit.frame(
            of: window, tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visible: Self.shortScreen)
        let content = SettingsWindowFit.contentHeight(
            tabHeight: Self.tabHeight, chromeHeight: Self.chrome, visibleScreenHeight: Self.shortScreen.height
        )
        #expect(fitted.height - Self.chrome == content)
    }
}
