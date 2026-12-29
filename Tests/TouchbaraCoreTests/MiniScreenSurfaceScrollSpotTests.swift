import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The surface's spot for a swipe (`MiniScreenSurface.scrollSpot`). The target's bounds come from its own window in the
/// stacking list, the panel frame and the display frames come from the surface, and the cover test comes from the
/// stacking. The panel is a normal covering window. Nothing here posts or reads a window.
@Suite("mini screen surface scroll spot")
struct MiniScreenSurfaceScrollSpotTests {
    private let screen = CGRect(x: 0, y: 0, width: 1736, height: 1133)
    private let panel = CGRect(x: 1000, y: 100, width: 200, height: 600)
    private let target = MiniScreenTarget(windowNumber: 42, ownerPID: 99)

    /// A window of the stacking list with full opacity, no click-through and no full-display overlay flag.
    private func stacked(_ number: CGWindowID, _ bounds: CGRect) -> StackedWindow {
        StackedWindow(windowNumber: number, bounds: bounds, alpha: 1)
    }

    /// A window-list read of window `number` at `bounds`, on layer 0, for building a surface with `make`.
    private func read(_ number: CGWindowID, _ bounds: CGRect) -> MiniScreenWindowRead {
        MiniScreenWindowRead(
            window: OnScreenWindow(ownerPID: 1, layer: 0, bounds: bounds, windowNumber: number),
            alpha: 1, sharingState: nil)
    }

    @Test("the target's bounds come from its own window in the list")
    func targetBoundsComeFromTheListedWindow() {
        // Input: window 42 is listed at (1000, 0, 200, 200), the panel is at its usual place, and the spot is
        // (1100, 150), inside the panel's area. Expected: (1100, 91), the one candidate inside that window. Why: the
        // candidates must lie inside the target window, and the surface finds the window's bounds itself.
        let surface = MiniScreenSurface(
            outlines: [], windows: [stacked(42, CGRect(x: 1000, y: 0, width: 200, height: 200))],
            panelFrame: panel, displayFrames: [screen])
        let spot = CGPoint(x: 1100, y: 150)
        #expect(surface.scrollSpot(for: spot, above: target) == CGPoint(x: 1100, y: 91))
    }

    @Test("a target that is not in the window list has no spot")
    func unlistedTargetHasNoSpot() {
        // Input: a target with window number 7, while only window 42 is listed. Expected: nil, so nothing
        // scrolls. Why: a window the surface cannot find has no bounds to keep a spot inside.
        let surface = MiniScreenSurface(
            outlines: [], windows: [stacked(42, screen)], panelFrame: panel, displayFrames: [screen])
        let unlisted = MiniScreenTarget(windowNumber: 7, ownerPID: 99)
        #expect(surface.scrollSpot(for: CGPoint(x: 500, y: 300), above: unlisted) == nil)
    }

    @Test("a target with no window number has no spot")
    func targetWithoutNumberHasNoSpot() {
        // Input: a target with no window number. Expected: nil. Why: the window cannot be matched in the list.
        let surface = MiniScreenSurface(
            outlines: [], windows: [stacked(42, screen)], panelFrame: panel, displayFrames: [screen])
        let anonymous = MiniScreenTarget(windowNumber: nil, ownerPID: 99)
        #expect(surface.scrollSpot(for: CGPoint(x: 500, y: 300), above: anonymous) == nil)
    }

    @Test("with no panel frame, a spot is kept unless a window above covers it")
    func noPanelKeepsTheSpot() {
        // Input: no panel frame, window 42 listed, and the spot (1100, 150). Expected: the spot itself. Why: without
        // a panel there is no area to keep clear, so only the cover rule applies.
        let surface = MiniScreenSurface(outlines: [], windows: [stacked(42, screen)], displayFrames: [screen])
        let spot = CGPoint(x: 1100, y: 150)
        #expect(surface.scrollSpot(for: spot, above: target) == spot)
    }

    @Test("a window above the target that covers the spot leaves no spot, when there is no panel")
    func aWindowAboveCoveringTheSpotGivesNoSpot() {
        // Input: window 7 above window 42 covers the spot (1100, 150), and there is no panel frame. Expected: nil.
        // Why: the existing cover rule still stops a swipe under a window above it.
        let above = stacked(7, CGRect(x: 1000, y: 100, width: 300, height: 300))
        let surface = MiniScreenSurface(outlines: [], windows: [above, stacked(42, screen)])
        #expect(surface.scrollSpot(for: CGPoint(x: 1100, y: 150), above: target) == nil)
    }

    @Test("the panel is a normal covering window, so a spot under it moves out from under it")
    func thePanelWindowCoversItsSpotAndTheSpotMovesOut() {
        // Input: the panel is listed as window 77 with its frame and is not click-through, above window 42, which
        // fills the screen. The spot (1100, 150) is under the panel. Expected: (1100, 91), the nearest free
        // candidate above the panel. Why: the panel is a covering window in the stacking, and the spot choice moves
        // the spot out of its area rather than letting the swipe go through the panel.
        let surface = MiniScreenSurface.make(
            outlines: [], reads: [read(77, panel), read(42, screen)], clickThroughNumbers: [],
            displayFrames: [screen], panelFrame: panel)
        #expect(surface.scrollSpot(for: CGPoint(x: 1100, y: 150), above: target) == CGPoint(x: 1100, y: 91))
    }

    @Test("a flush panel's off-display candidate is dropped, using the surface's display frames")
    func displayFramesDecideTheCandidates() {
        // Input: the panel at (1536, 100, 200, 600), flush with the screen's right edge, and the spot (1740, 400)
        // in its area. Expected: (1527, 400), the left candidate, because the right candidate lies off the
        // display. Why: a moved spot must lie on a display, and the display frames come from the surface.
        let flushRight = CGRect(x: 1536, y: 100, width: 200, height: 600)
        let surface = MiniScreenSurface(
            outlines: [], windows: [stacked(42, screen)], panelFrame: flushRight, displayFrames: [screen])
        #expect(surface.scrollSpot(for: CGPoint(x: 1740, y: 400), above: target) == CGPoint(x: 1527, y: 400))
    }

    @Test("with no display frames, no candidate lies on a display, so the spot is nil")
    func noDisplayFramesGiveNoSpotInsideThePanelArea() {
        // Input: the same flush panel and spot, with no display frames. Expected: nil. Why: a candidate must lie
        // on a display, and with none given, no candidate does.
        let flushRight = CGRect(x: 1536, y: 100, width: 200, height: 600)
        let surface = MiniScreenSurface(
            outlines: [], windows: [stacked(42, screen)], panelFrame: flushRight)
        #expect(surface.scrollSpot(for: CGPoint(x: 1740, y: 400), above: target) == nil)
    }
}
