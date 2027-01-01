import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The covering rule for full-display overlays: a window at the Dock's window level (20) or above that holds a
/// whole display is not counted as covering, so a swipe on the window beneath it still scrolls. The window list
/// gives each window's layer and bounds, and the display frames come from the display reader. The dumped cases
/// are 14 windows, with their numbers, layers and bounds.
@Suite("Mini screen covering: full-display overlays at the Dock's window level and above")
struct MiniScreenFullDisplayOverlayTests {
    /// The built-in display the dump was read on: 1736 by 1133 points, at the origin.
    static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// A second display to the right of the built-in one: 1920 by 1080 points.
    static let secondDisplay = CGRect(x: 1736, y: 0, width: 1920, height: 1080)

    /// A spot inside the front app window of the dump, and clear of the menu strip and the bar.
    static let spot = CGPoint(x: 300, y: 300)

    /// The front app window of the dump: number 1973, at layer 0.
    static let frontAppTarget = MiniScreenTarget(windowNumber: 1973, ownerPID: 1)

    /// A window-list read of window `number` at `layer` with `bounds`, with an opacity of 1 as the dump gives.
    static func read(_ number: CGWindowID, layer: Int, bounds: CGRect) -> MiniScreenWindowRead {
        MiniScreenWindowRead(
            window: OnScreenWindow(ownerPID: 1, layer: layer, bounds: bounds, windowNumber: number), alpha: 1,
            sharingState: nil)
    }

    /// The 14 windows of the dump, front to back. Rows 0 to 3 are the full-display overlays above the menu bar,
    /// at layers 26, 2147483646, 2004 and 2001 (the last one 30000 by 30000 points). Row 4 is the menu bar's
    /// strip at layer 25 and row 5 is the Touchbara bar at layer 19. Rows 6 to 13 are app windows at layer 0,
    /// and row 6 is the front one.
    static let dumpedReads: [MiniScreenWindowRead] = [
        read(17, layer: 26, bounds: display),
        read(23098, layer: 2_147_483_646, bounds: display),
        read(23093, layer: 2004, bounds: display),
        read(23092, layer: 2001, bounds: CGRect(x: -15000, y: -15000, width: 30000, height: 30000)),
        read(22920, layer: 25, bounds: CGRect(x: 0, y: 0, width: 1736, height: 45)),
        read(22100, layer: 19, bounds: CGRect(x: 0, y: 1073, width: 1736, height: 60)),
        read(1973, layer: 0, bounds: CGRect(x: 17, y: 71, width: 1736, height: 1002)),
        read(15784, layer: 0, bounds: CGRect(x: 0, y: 40, width: 1736, height: 1033)),
        read(21408, layer: 0, bounds: CGRect(x: 55, y: 233, width: 1161, height: 698)),
        read(20529, layer: 0, bounds: CGRect(x: 834, y: 166, width: 740, height: 765)),
        read(22084, layer: 0, bounds: CGRect(x: 821, y: 597, width: 860, height: 469)),
        read(19486, layer: 0, bounds: CGRect(x: 48, y: 710, width: 798, height: 341)),
        read(15688, layer: 0, bounds: CGRect(x: 174, y: 110, width: 935, height: 556)),
        read(15472, layer: 0, bounds: CGRect(x: 387, y: 296, width: 1057, height: 620))
    ]

    /// The surface the controller builds from the dump's reads, with `displayFrames` as the display frames.
    static func dumpedSurface(displayFrames: [CGRect]) -> MiniScreenSurface {
        MiniScreenSurface.make(
            outlines: [], reads: dumpedReads, clickThroughNumbers: [], displayFrames: displayFrames)
    }

    /// Whether a window at `layer` with `bounds` is a full-display overlay, with the built-in display as the only one.
    static func isOverlay(layer: Int, bounds: CGRect) -> Bool {
        MiniScreenStacking.isFullDisplayOverlay(layer: layer, bounds: bounds, displayFrames: [display])
    }

    /// `perSide` by `perSide` spots spread evenly over `frame`, each at the centre of its cell.
    static func gridSpots(over frame: CGRect, perSide: Int) -> [CGPoint] {
        var spots: [CGPoint] = []
        for column in 0..<perSide {
            for row in 0..<perSide {
                let spotX = frame.minX + (CGFloat(column) + 0.5) * frame.width / CGFloat(perSide)
                let spotY = frame.minY + (CGFloat(row) + 0.5) * frame.height / CGFloat(perSide)
                spots.append(CGPoint(x: spotX, y: spotY))
            }
        }
        return spots
    }

    @Test(
        "a window above the menu bar's layer that holds the whole display is a full-display overlay",
        arguments: [26, 2004, 2_147_483_646])
    func wholeDisplayAboveMenuBarIsOverlay(layer: Int) {
        // Input: a window at layer 26, 2004 or 2147483646 (all above the menu bar's 25) whose bounds are the built-in
        // display. Expected: an overlay. Why: these are the overlays the dump read over the whole display.
        #expect(Self.isOverlay(layer: layer, bounds: Self.display))
    }

    @Test(
        "a window below the Dock's window level is not an overlay, even over the whole display",
        arguments: [0, 19])
    func wholeDisplayBelowDockLevelIsNotOverlay(layer: Int) {
        // Input: a window at layer 0 or 19 (the Touchbara bar), with the built-in display as its bounds.
        // Expected: not an overlay, so it still covers. Why: only a layer at the Dock's window level (20)
        // or above is skipped.
        #expect(!Self.isOverlay(layer: layer, bounds: Self.display))
    }

    @Test("a window above the menu bar's layer that covers only part of the display is not an overlay")
    func partialWindowAboveMenuBarIsNotOverlay() {
        // Input: a window at layer 26 of 400 by 300 points at (200, 200), inside the display. Expected: not an overlay,
        // so it still covers the spots it holds. Why: the skip is only for a window that holds a whole display.
        let partial = CGRect(x: 200, y: 200, width: 400, height: 300)
        #expect(!Self.isOverlay(layer: 26, bounds: partial))
    }

    @Test("a window one point short of a display edge is not a whole-display window")
    func windowOnePointShortIsNotOverlay() {
        // Input: at layer 26, a window one point short of the display's bottom edge, and one shifted one point to
        // the right. Expected: neither is an overlay, since the bounds must hold the display entirely. Why: the test
        // is exact: a window that misses a display edge by any amount is not a whole-display window.
        #expect(!Self.isOverlay(layer: 26, bounds: CGRect(x: 0, y: 0, width: 1736, height: 1132)))
        #expect(!Self.isOverlay(layer: 26, bounds: CGRect(x: 1, y: 0, width: 1736, height: 1133)))
    }

    @Test("a window above the menu bar's layer that holds another display whole is an overlay")
    func windowHoldingAnotherDisplayIsOverlay() {
        // Input: at layer 26, a window from x 1000 to 3656 and y 0 to 1133. It holds the second display whole
        // (x 1736 to 3656, y 0 to 1080) and only part of the built-in one. Expected: an overlay. Why: the rule
        // is for a whole display on any screen, so an overlay spanning another display stops counting too.
        let spanning = CGRect(x: 1000, y: 0, width: 2656, height: 1133)
        let displays = [Self.display, Self.secondDisplay]
        #expect(MiniScreenStacking.isFullDisplayOverlay(layer: 26, bounds: spanning, displayFrames: displays))
    }

    @Test("with no display frames given, no window is a full-display overlay")
    func noDisplayFramesMeansNoOverlay() {
        // Input: at layer 26, a window with the built-in display as its bounds, and an empty list of display frames.
        // Expected: not an overlay, since there is no display for it to hold. Why: without display frames the covering
        // rule is the one it was before.
        #expect(!MiniScreenStacking.isFullDisplayOverlay(layer: 26, bounds: Self.display, displayFrames: []))
    }

    @Test("a flagged overlay does not cover the spot beneath it, and an unflagged window does")
    func flaggedOverlayDoesNotCover() {
        // Input: target window 1 over the whole display, with window 2 above it over the same display, first flagged as
        // an overlay and then not flagged. Expected: the target is not covered when window 2 is flagged, and is covered
        // when it is not. Why: the covering rule reads the flag, so a flagged window must not count.
        let target = StackedWindow(windowNumber: 1, bounds: Self.display, alpha: 1)
        let flagged = StackedWindow(
            windowNumber: 2, bounds: Self.display, alpha: 1, isFullDisplayOverlay: true)
        let unflagged = StackedWindow(windowNumber: 2, bounds: Self.display, alpha: 1)
        #expect(!MiniScreenStacking.isCovered(target: 1, at: Self.spot, in: [flagged, target]))
        #expect(MiniScreenStacking.isCovered(target: 1, at: Self.spot, in: [unflagged, target]))
    }

    @Test("the dumped window set: make flags exactly the four overlays above the menu bar")
    func dumpedSetFlagsExactlyTheOverlays() {
        // Input: the dump's 14 reads with the built-in display given. Expected: the overlay flag is set for rows 0
        // to 3 and clear for the other ten. Why: the flag comes from each read's layer and bounds, so only these
        // rows qualify.
        let flags = Self.dumpedSurface(displayFrames: [Self.display]).windows.map(\.isFullDisplayOverlay)
        #expect(flags == [true, true, true, true] + Array(repeating: false, count: 10))
    }

    @Test("the dumped window set: the front app window has no covered spot once its overlays are skipped")
    func dumpedFrontAppWindowIsNotCovered() {
        // Input: the dump's 14 windows and the built-in display, with the spot (300, 300) inside the front app
        // window (number 1973). Expected: not covered, since the four overlays above the menu bar are skipped and
        // the menu strip and the bar do not reach the spot. Why: before the fix the overlays covered it, so every
        // swipe there was refused.
        let surface = Self.dumpedSurface(displayFrames: [Self.display])
        #expect(!surface.isCovered(Self.spot, above: Self.frontAppTarget))
    }

    @Test("the dumped window set: none of the 81 sample spots over the front app window is covered")
    func dumpedFrontAppWindowHasNoCoveredSampleSpot() {
        // Input: a 9 by 9 grid of spots over the front app window (17, 71, 1736 by 1002), with the dump's windows
        // and the built-in display. Expected: 81 spots, none covered. Why: the same sample read 0 of 81
        // covered without the overlays and 81 of 81 with them.
        let surface = Self.dumpedSurface(displayFrames: [Self.display])
        let spots = Self.gridSpots(over: CGRect(x: 17, y: 71, width: 1736, height: 1002), perSide: 9)
        #expect(spots.count == 81)
        #expect(spots.filter { surface.isCovered($0, above: Self.frontAppTarget) }.isEmpty)
    }

    @Test("the dumped window set: the menu bar still covers the strip above the window beneath it")
    func dumpedMenuBarStillCovers() {
        // Input: the dump's windows and the built-in display, the target the app window at row 7 (number 15784,
        // which starts at y 40), and the spot (300, 42) in the strip the menu bar at layer 25 holds. Expected:
        // covered, since the menu bar is not an overlay. Why: only a whole-display window at the Dock's level
        // or above is skipped, and the menu bar's strip is not one.
        let surface = Self.dumpedSurface(displayFrames: [Self.display])
        let target = MiniScreenTarget(windowNumber: 15784, ownerPID: 1)
        #expect(surface.isCovered(CGPoint(x: 300, y: 42), above: target))
    }

    @Test("the dumped window set: the Touchbara bar still covers the strip above a window beneath it")
    func dumpedBarStillCovers() {
        // Input: the dump's windows, plus a full-display window at layer 0 (number 99) beneath all of them, with
        // the built-in display given, and the spot (300, 1100) in the bar's strip (y 1073 to 1133). Expected:
        // covered, since the bar at layer 19 is not an overlay.
        let reads = Self.dumpedReads + [Self.read(99, layer: 0, bounds: Self.display)]
        let surface = MiniScreenSurface.make(
            outlines: [], reads: reads, clickThroughNumbers: [], displayFrames: [Self.display])
        #expect(
            surface.isCovered(
                CGPoint(x: 300, y: 1100), above: MiniScreenTarget(windowNumber: 99, ownerPID: 1)))
    }

    @Test("the dumped window set without display frames: the overlays still cover, as before")
    func dumpedOverlaysCoverWithoutDisplayFrames() {
        // Input: the dump's windows with no display frames given, so the default applies. Expected: the front app
        // window is covered. Why: without a display to hold, no window is an overlay, so the old covering result is
        // kept.
        let surface = MiniScreenSurface.make(outlines: [], reads: Self.dumpedReads, clickThroughNumbers: [])
        #expect(surface.isCovered(Self.spot, above: Self.frontAppTarget))
    }

    @Test("a partial window above the menu bar's layer still covers a spot it holds")
    func partialWindowAboveMenuBarStillCovers() {
        // Input: a window at layer 26 of 400 by 300 points at (200, 200), holding the spot (300, 300), above a
        // full-display window at layer 0 (number 1), with the built-in display given. Expected: covered, since the
        // partial window is not an overlay. Why: the skip is only for a window that covers a whole display.
        let partial = Self.read(2, layer: 26, bounds: CGRect(x: 200, y: 200, width: 400, height: 300))
        let beneath = Self.read(1, layer: 0, bounds: Self.display)
        let surface = MiniScreenSurface.make(
            outlines: [], reads: [partial, beneath], clickThroughNumbers: [], displayFrames: [Self.display])
        #expect(surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 1, ownerPID: 1)))
    }

    @Test(
        "a full-display window below the Dock's window level still covers a spot beneath it",
        arguments: [0, 19])
    func wholeDisplayBelowDockLevelStillCovers(layer: Int) {
        // Input: a full-display window at layer 0 or 19 above a full-display window at layer 0 (number 1),
        // with the built-in display given. Expected: the spot is covered. Why: these levels are below the
        // Dock's window level, so they keep covering, as normal windows and the Touchbara bar do.
        let top = Self.read(2, layer: layer, bounds: Self.display)
        let beneath = Self.read(1, layer: 0, bounds: Self.display)
        let surface = MiniScreenSurface.make(
            outlines: [], reads: [top, beneath], clickThroughNumbers: [], displayFrames: [Self.display])
        #expect(surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 1, ownerPID: 1)))
    }

    @Test("a window at layer 23 holding the whole display does not cover the front app window")
    func notificationCenterWindowDoesNotCoverFrontAppWindow() {
        // Input: the reported window list, with a layer 23 Notification Center window (alpha 1)
        // holding the whole built-in display in front of the dumped windows, and the spot (300, 300)
        // in the front app window (number 1973). Expected: not covered. Why: a window at the Dock's
        // level or above that holds a whole display is an overlay; before the fix this window
        // covered every spot, so every swipe on the front app window scrolled nothing.
        let notificationCenter = Self.read(23_501, layer: 23, bounds: Self.display)
        let surface = MiniScreenSurface.make(
            outlines: [], reads: [notificationCenter] + Self.dumpedReads, clickThroughNumbers: [],
            displayFrames: [Self.display])
        #expect(!surface.isCovered(Self.spot, above: Self.frontAppTarget))
    }

    @Test(
        "a window at the Dock's level or above that holds the whole display is a full-display overlay",
        arguments: [20, 23, 25])
    func wholeDisplayAtDockLevelOrAboveIsOverlay(layer: Int) {
        // Input: a window at layer 20 (the Dock's window level), 23 (the Notification Center window) or 25
        // (the menu bar's level), with the built-in display as its bounds. Expected: an overlay, so the
        // covering rule does not count it. Why: the cut is the Dock's level and up, so the layer 23 window
        // of the report is skipped.
        #expect(Self.isOverlay(layer: layer, bounds: Self.display))
    }

    @Test(
        "a full-display window at the Dock's window level or above does not cover a spot beneath it",
        arguments: [20, 23, 25])
    func wholeDisplayAtDockLevelOrAboveDoesNotCover(layer: Int) {
        // Input: a full-display window at layer 20, 23 or 25 above a full-display window at layer 0
        // (number 1), with the built-in display given, and the spot (300, 300). Expected: not covered.
        // Why: at or above the Dock's level a whole-display window is an overlay, so the window beneath
        // keeps its swipes.
        let top = Self.read(2, layer: layer, bounds: Self.display)
        let beneath = Self.read(1, layer: 0, bounds: Self.display)
        let surface = MiniScreenSurface.make(
            outlines: [], reads: [top, beneath], clickThroughNumbers: [], displayFrames: [Self.display])
        #expect(!surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 1, ownerPID: 1)))
    }

    @Test("a floating window (layer 3) that fills the display still covers a spot beneath it")
    func floatingWholeDisplayWindowStillCovers() {
        // Input: a full-display window at layer 3 (the floating window level) above a full-display
        // window at layer 0 (number 1), with the built-in display given, and the spot (300, 300).
        // Expected: covered. Why: layer 3 is below the Dock's window level, so a floating window that
        // fills the display keeps covering, as normal windows do.
        let top = Self.read(2, layer: 3, bounds: Self.display)
        let beneath = Self.read(1, layer: 0, bounds: Self.display)
        let surface = MiniScreenSurface.make(
            outlines: [], reads: [top, beneath], clickThroughNumbers: [], displayFrames: [Self.display])
        #expect(surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 1, ownerPID: 1)))
    }
}
