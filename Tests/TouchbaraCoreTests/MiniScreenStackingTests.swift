import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The stacking rule of the mini screen's map: which outline a touch lands on, and whether a spot on the
/// real screen is hidden by a window above the window the touch aims at. Pure: the caller passes the
/// outlines and the window list, and gets back an outline and a yes or a no.
@Suite("Mini screen stacking")
struct MiniScreenStackingTests {
    /// The built-in display at the origin, 1736 by 1133 points, the space the window list gives.
    static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)
    /// A spot over the target window, in screen points.
    static let spot = CGPoint(x: 300, y: 300)

    /// A window as the stacking rule sees it: its number, its screen rectangle, its opacity, and whether
    /// it lets touches through. `alpha` is nil when the window list gave no opacity.
    static func window(
        _ number: CGWindowID?, left: CGFloat, top: CGFloat, width: CGFloat, height: CGFloat,
        alpha: Double? = 1, clickThrough: Bool = false
    ) -> StackedWindow {
        StackedWindow(
            windowNumber: number,
            bounds: CGRect(x: left, y: top, width: width, height: height),
            alpha: alpha, isClickThrough: clickThrough)
    }

    /// The window a touch aims at: number 200, an ordinary app window at (100, 100), 600 by 400
    /// points, which holds the spot `spot`.
    static func targetWindow() -> StackedWindow {
        Self.window(200, left: 100, top: 100, width: 600, height: 400)
    }

    /// The back outline of the overlap tests: Safari, window 100, at (0, 0), 100 by 100 map points.
    static func backOutline() -> MiniScreenOutline {
        Self.outline(100, appName: "Safari", frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    /// The front outline of the overlap tests: Terminal, window 200, at (50, 50), 100 by 100 map
    /// points, drawn over the back outline.
    static func frontOutline() -> MiniScreenOutline {
        Self.outline(200, appName: "Terminal", frame: CGRect(x: 50, y: 50, width: 100, height: 100))
    }

    /// An outline owned by process 100 for the app `appName`, of window `number`, at the given map
    /// frame. Its accessibility name is '<app name> window'.
    static func outline(_ number: CGWindowID?, appName: String, frame: CGRect) -> MiniScreenOutline {
        MiniScreenOutline(
            windowNumber: number, ownerPID: 100, appName: appName, name: "\(appName) window", frame: frame)
    }

    @Test("the front-most outline at a point wins, so the last outline holding it is chosen")
    func frontMostOutlineAtAPointWins() {
        // Input: two overlapping outlines given back to front, and a point at (75, 75) inside both.
        // Expected: the front outline. Why: the map draws the outlines back to front, so the outline
        // drawn last is the one a touch sees on top.
        let outlines = [Self.backOutline(), Self.frontOutline()]
        let winner = MiniScreenStacking.outline(at: CGPoint(x: 75, y: 75), in: outlines)
        #expect(winner == Self.frontOutline())
    }

    @Test("a point the back outline alone holds gives that outline")
    func pointInOnlyTheBackOutlineGivesTheBackOutline() {
        // Input: the same two outlines and a point at (10, 10), which only the back outline holds.
        // Expected: the back outline, because nothing is drawn over that spot.
        let outlines = [Self.backOutline(), Self.frontOutline()]
        let winner = MiniScreenStacking.outline(at: CGPoint(x: 10, y: 10), in: outlines)
        #expect(winner == Self.backOutline())
    }

    @Test("the list order is kept, so swapping the outlines swaps the winner of their overlap")
    func swappingTheListOrderSwapsTheWinner() {
        // Input: the same two outlines listed front to back instead, and the point at (75, 75) inside
        // both. Expected: the outline listed last, which was the back one before. Why: the list is
        // the order the map draws the outlines in, and nothing else says which one is on top.
        let frontToBack = [Self.frontOutline(), Self.backOutline()]
        let winner = MiniScreenStacking.outline(at: CGPoint(x: 75, y: 75), in: frontToBack)
        #expect(winner == Self.backOutline())
    }

    @Test("a point on the near edge of an outline is inside it, and on the far edge it is outside")
    func outlineEdgesFollowRectContainment() {
        // Input: one outline at (100, 100), 200 by 150 map points, a point at its top-left corner
        // (100, 100) and a point at its bottom-right corner (300, 250). Expected: the corner point
        // gives the outline and the far point gives nil. Why: containment is CGRect.contains, which
        // counts the top-left edge as inside and the bottom-right edge as outside.
        let outline = Self.outline(
            100, appName: "Safari", frame: CGRect(x: 100, y: 100, width: 200, height: 150))
        #expect(MiniScreenStacking.outline(at: CGPoint(x: 100, y: 100), in: [outline]) == outline)
        #expect(MiniScreenStacking.outline(at: CGPoint(x: 300, y: 250), in: [outline]) == nil)
    }

    @Test("a point in no outline gives nil, and so does an empty list")
    func pointInNoOutlineGivesNil() {
        // Input: two outlines away from the point (900, 700), and an empty list. Expected: nil both
        // times, because a touch on empty ground raises no window.
        let outlines = [
            Self.outline(100, appName: "Safari", frame: CGRect(x: 0, y: 0, width: 100, height: 100)),
            Self.outline(200, appName: "Terminal", frame: CGRect(x: 100, y: 100, width: 50, height: 50))
        ]
        #expect(MiniScreenStacking.outline(at: CGPoint(x: 900, y: 700), in: outlines) == nil)
        #expect(MiniScreenStacking.outline(at: CGPoint(x: 900, y: 700), in: []) == nil)
    }

    @Test("the outline that comes back is the one from the list, window number and name and all")
    func winnerIsTheOutlineFromTheList() {
        // Input: two overlapping outlines, the front one numbered 42 and named 'Terminal window',
        // and a point at (150, 150) inside both. Expected: the whole front outline back, with window
        // number 42, that name and its frame. Why: the caller raises the window it stands for.
        let back = Self.outline(100, appName: "Safari", frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        let front = Self.outline(
            42, appName: "Terminal", frame: CGRect(x: 100, y: 100, width: 200, height: 200))
        let winner = MiniScreenStacking.outline(at: CGPoint(x: 150, y: 150), in: [back, front])
        #expect(winner == front)
        #expect(winner?.windowNumber == 42)
        #expect(winner?.name == "Terminal window")
    }

    @Test("a window in front that holds the spot covers it")
    func windowInFrontHoldingTheSpotCoversIt() {
        // Input: an opaque window at (0, 0), 400 by 500 points, listed in front of the target, and
        // the spot at (300, 300) inside both. Expected: covered, because a swipe there moves the
        // window in front instead of the target.
        let covering = Self.window(100, left: 0, top: 0, width: 400, height: 500)
        let windows = [covering, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }

    @Test("a window in front that does not hold the spot leaves it uncovered")
    func windowInFrontMissingTheSpotDoesNotCoverIt() {
        // Input: a window at (1200, 120), 400 by 600 points, in front of the target, and the spot at
        // (300, 300) outside it. Expected: not covered, so the swipe scrolls the target.
        let covering = Self.window(100, left: 1200, top: 120, width: 400, height: 600)
        let windows = [covering, Self.targetWindow()]
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }

    @Test("a window listed behind the target never covers, however opaque and however large it is")
    func windowBehindTheTargetNeverCovers() {
        // Input: the target window first and an opaque window over the whole display after it, so
        // that window is behind the target, and the spot over the target. Expected: not covered.
        // Why: the list order is the stacking order, and a window behind hides nothing from a touch.
        let behind = Self.window(
            100, left: 0, top: 0, width: Self.display.width, height: Self.display.height)
        let windows = [Self.targetWindow(), behind]
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }

    @Test("the menu bar in front covers a spot inside it")
    func menuBarInFrontCoversASpotInsideIt() {
        // Input: the menu bar's window, the top 45 points of the display, listed alone in front of
        // the target, and a spot at (868, 22) inside it. Expected: covered, because a swipe under
        // the menu bar must scroll nothing.
        let menuBar = Self.window(12, left: 0, top: 0, width: 1736, height: 45)
        let windows = [menuBar, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 868, y: 22), in: windows))
    }

    @Test("the Dock in front covers a spot inside it")
    func dockInFrontCoversASpotInsideIt() {
        // Input: the bottom Dock at (490, 1043), 756 by 90 points, listed alone in front of the
        // target, and a spot at (868, 1098) inside it. Expected: covered, because the Dock takes
        // that strip of the screen.
        let dock = Self.window(18, left: 490, top: 1043, width: 756, height: 90)
        let windows = [dock, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 868, y: 1098), in: windows))
    }

    @Test("the bar in front covers a spot inside it")
    func barInFrontCoversASpotInsideIt() {
        // Input: the bar's own window, the full width strip just above the Dock at (0, 1005), 1736
        // by 38 points, listed alone in front of the target, and a spot at (868, 1024) inside it.
        // Expected: covered, because the bar's row is above the target at that spot.
        let bar = Self.window(24, left: 0, top: 1005, width: 1736, height: 38)
        let windows = [bar, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 868, y: 1024), in: windows))
    }

    @Test("a floating panel in front covers a spot inside it")
    func floatingPanelInFrontCoversASpotInsideIt() {
        // Input: a panel at (1180, 120), 420 by 620 points, listed alone in front of the target,
        // and a spot at (1390, 430) inside it. Expected: covered, because a panel above the target
        // hides what is under it.
        let panel = Self.window(30, left: 1180, top: 120, width: 420, height: 620)
        let windows = [panel, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 1390, y: 430), in: windows))
    }

    @Test("a Settings window in front covers a spot inside it")
    func settingsWindowInFrontCoversASpotInsideIt() {
        // Input: the app's own Settings window at (428, 240), 880 by 660 points, listed alone in
        // front of the target, and a spot at (868, 570) inside it. Expected: covered, because a
        // Settings window is a window like any other, and nothing marks it as an app's own.
        let settings = Self.window(36, left: 428, top: 240, width: 880, height: 660)
        let windows = [settings, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 868, y: 570), in: windows))
    }

    @Test("a window that lets touches through never covers, in front and opaque as it is")
    func clickThroughWindowNeverCovers() {
        // Input: a window at (0, 0), 400 by 500 points, opaque, holding the spot and marked as
        // letting touches through, which is how the mini screen's own windows are listed. Expected: not
        // covered, because a touch on such a window belongs to the map and never reaches below.
        let passing = Self.window(100, left: 0, top: 0, width: 400, height: 500, clickThrough: true)
        let windows = [passing, Self.targetWindow()]
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }

    @Test("a window below the covering opacity does not cover, at opacity 0 and just under one tenth")
    func alphaBelowTheCoveringAlphaDoesNotCover() {
        // Input: two windows in front of the target, one at opacity 0 and one at 0.0999, each
        // holding the spot. Expected: not covered both times, because an invisible overlay hides
        // nothing and a window barely opaque does not hide what is behind it.
        let invisible = Self.window(100, left: 0, top: 0, width: 400, height: 500, alpha: 0)
        let faint = Self.window(101, left: 0, top: 0, width: 400, height: 500, alpha: 0.0999)
        let target = Self.targetWindow()
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: [invisible, target]))
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: [faint, target]))
    }

    @Test("a window at the covering opacity covers, and the covering opacity is one tenth")
    func alphaAtTheCoveringAlphaCovers() {
        // Input: a window in front of the target at opacity exactly
        // MiniScreenStacking.minimumCoveringAlpha, another at opacity 1, and the spot inside both.
        // Expected: both cover, and the covering opacity is 0.1. Why: the edge is the rule's own
        // constant, so a test writing 0.1 by hand would pass while the rule moved.
        #expect(MiniScreenStacking.minimumCoveringAlpha == 0.1)
        let atThreshold = Self.window(
            100, left: 0, top: 0, width: 400, height: 500, alpha: MiniScreenStacking.minimumCoveringAlpha)
        let opaque = Self.window(101, left: 0, top: 0, width: 400, height: 500, alpha: 1)
        let target = Self.targetWindow()
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: [atThreshold, target]))
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: [opaque, target]))
    }

    @Test("a window whose opacity the window list did not give counts as covering")
    func unknownAlphaCountsAsCovering() {
        // Input: a window in front of the target with no opacity given, holding the spot. Expected:
        // covered, because an unknown opacity fails closed, so the swipe scrolls nothing rather
        // than the wrong window.
        let unknown = Self.window(100, left: 0, top: 0, width: 400, height: 500, alpha: nil)
        let windows = [unknown, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }

    @Test("a transparent window over the whole display in front does not hide the target")
    func invisibleFullDisplayOverlayDoesNotCover() {
        // Input: a transparent overlay over the whole display, 1736 by 1133 points at opacity 0,
        // listed in front of the target, and the spot over the target. Expected: not covered. Why:
        // the window list carries such overlays above every app window, and counting them as
        // covering would stop every swipe on the map.
        let overlay = Self.window(
            100, left: 0, top: 0, width: Self.display.width, height: Self.display.height, alpha: 0)
        let windows = [overlay, Self.targetWindow()]
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }

    @Test("an opaque window over the whole display in front covers any spot on the display")
    func fullDisplayOpaqueWindowCoversAnySpot() {
        // Input: an opaque window over the whole display in front of the target, and four spots on
        // the display, three corners and the middle. Expected: covered at every one, because the
        // window holds every point the display shows.
        let overlay = Self.window(
            100, left: 0, top: 0, width: Self.display.width, height: Self.display.height)
        let windows = [overlay, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 0, y: 0), in: windows))
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 1735, y: 1132), in: windows))
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 1735, y: 0), in: windows))
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 868, y: 566), in: windows))
    }

    @Test("the covering window's near edge covers and its far edge does not")
    func coveringEdgesFollowRectContainment() {
        // Input: a window at (200, 200), 400 by 300 points, in front of the target, a spot at its
        // top-left corner (200, 200) and a spot at its bottom-right corner (600, 500). Expected:
        // the first spot is covered and the second is not, because containment is CGRect.contains.
        let covering = Self.window(100, left: 200, top: 200, width: 400, height: 300)
        let windows = [covering, Self.targetWindow()]
        #expect(MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 200, y: 200), in: windows))
        #expect(!MiniScreenStacking.isCovered(target: 200, at: CGPoint(x: 600, y: 500), in: windows))
    }

    @Test("a window with no area in front never covers")
    func zeroSizeWindowNeverCovers() {
        // Input: a window of zero width and zero height at the spot, in front of the target.
        // Expected: not covered, because a window with no area holds no point at all.
        let empty = Self.window(100, left: 300, top: 300, width: 0, height: 0)
        let windows = [empty, Self.targetWindow()]
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }

    @Test("a target with no window number is covered, whatever the list holds")
    func targetWithNoWindowNumberIsCovered() {
        // Input: the target has no number, first with no windows at all and then with an opaque
        // window in front that does not hold the spot. Expected: covered both times, because a
        // window with no number has no place in the list, so what is above it cannot be worked out
        // and the rule fails closed.
        let away = Self.window(100, left: 1200, top: 120, width: 400, height: 600)
        #expect(MiniScreenStacking.isCovered(target: nil, at: Self.spot, in: []))
        #expect(MiniScreenStacking.isCovered(target: nil, at: Self.spot, in: [away, Self.targetWindow()]))
    }

    @Test("a target whose number the list does not carry is covered")
    func targetOutsideTheListIsCovered() {
        // Input: target 700, which the list does not carry, and two opaque windows, one in front of
        // the other, neither holding the spot. Expected: covered, because without the target's own
        // place in the list nothing can be said about what is above it, so the rule fails closed.
        let front = Self.window(100, left: 1200, top: 120, width: 400, height: 600)
        let behind = Self.window(300, left: 900, top: 900, width: 300, height: 200)
        let windows = [front, behind]
        #expect(MiniScreenStacking.isCovered(target: 700, at: Self.spot, in: windows))
    }

    @Test("when two windows carry the target's number, the first one is the target")
    func firstWindowOfTheTargetNumberIsTheTarget() {
        // Input: target 200, an opaque window holding the spot, and two windows of number 200 that
        // hold the spot too. Expected: not covered when the list starts with the first window of
        // that number, and covered when a window sits in front of it. Why: the first window of that
        // number fixes the target's place in the list, so every window after it is behind the
        // target and covers nothing.
        let numbered = Self.window(200, left: 0, top: 0, width: 400, height: 500)
        let covering = Self.window(100, left: 0, top: 0, width: 400, height: 500)
        let startingWithTheTarget = [numbered, covering, numbered]
        let withAWindowInFront = [covering, numbered, covering, numbered]
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: startingWithTheTarget))
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: withAWindowInFront))
    }

    @Test("an empty window list covers the spot")
    func emptyWindowListCovers() {
        // Input: target 200 and no windows at all. Expected: covered, because the stacking is
        // unknown and the rule fails closed rather than let a swipe scroll a window nobody can
        // place.
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: []))
    }

    @Test("the same window covers before the target and does not cover after it")
    func listOrderDecidesCoverage() {
        // Input: the same two windows, the target and an opaque window holding the spot, listed in
        // both orders. Expected: covered with the window first, and not covered with it last. Why:
        // the list order is the stacking order and nothing sorts it again.
        let covering = Self.window(100, left: 0, top: 0, width: 400, height: 500)
        let target = Self.targetWindow()
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: [covering, target]))
        #expect(!MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: [target, covering]))
    }

    @Test("coverage follows the list position alone, with the covering window first and the target last")
    func listPositionAloneDecidesCoverage() {
        // Input: an opaque window over the whole display as the first element of the list, two
        // smaller windows between it and the target, and the target as the last element. Expected:
        // covered. Why: a StackedWindow carries nothing but bounds, opacity and the click-through
        // flag, so the place in the list is the only thing that says which window is above which.
        let overlay = Self.window(
            100, left: 0, top: 0, width: Self.display.width, height: Self.display.height)
        let windows = [
            overlay,
            Self.window(300, left: 200, top: 200, width: 300, height: 200),
            Self.window(400, left: 600, top: 600, width: 300, height: 200),
            Self.targetWindow()
        ]
        #expect(MiniScreenStacking.isCovered(target: 200, at: Self.spot, in: windows))
    }
}
