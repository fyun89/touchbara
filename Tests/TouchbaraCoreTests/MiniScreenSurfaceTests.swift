import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen touch surface")
struct MiniScreenSurfaceTests {
    /// The full-screen bounds the test windows share, so a spot inside them is inside every window.
    static let fullScreen = CGRect(x: 0, y: 0, width: 500, height: 500)

    /// A spot inside `fullScreen`.
    static let spot = CGPoint(x: 100, y: 100)

    /// An outline for window `number` of the process `pid`, drawn at the map frame `frame`.
    static func outline(number: CGWindowID?, pid: pid_t, frame: CGRect) -> MiniScreenOutline {
        MiniScreenOutline(windowNumber: number, ownerPID: pid, appName: "App", name: "App", frame: frame)
    }

    /// A window of the stacking list over the whole screen, with the given opacity and click-through flag.
    static func stacked(_ number: CGWindowID?, alpha: Double?, clickThrough: Bool) -> StackedWindow {
        StackedWindow(windowNumber: number, bounds: fullScreen, alpha: alpha, isClickThrough: clickThrough)
    }

    /// A window-list read over the whole screen, for `make`.
    static func read(_ number: CGWindowID?, alpha: Double?) -> MiniScreenWindowRead {
        MiniScreenWindowRead(
            window: OnScreenWindow(ownerPID: 10, layer: 0, bounds: fullScreen, windowNumber: number),
            alpha: alpha, sharingState: nil)
    }

    @Test("a touch lands on the front-most outline that holds its point")
    func touchLandsOnFrontOutline() {
        // Input: two outlines, back to front, that both hold map point (60, 60): window 1 of process 10,
        // then window 2 of process 20. Expected: the target is window 2 of process 20, since the last
        // outline in the list is the front one.
        let back = Self.outline(number: 1, pid: 10, frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let front = Self.outline(number: 2, pid: 20, frame: CGRect(x: 50, y: 50, width: 100, height: 100))
        let surface = MiniScreenSurface(outlines: [back, front], windows: [])
        #expect(
            surface.target(atMapPoint: CGPoint(x: 60, y: 60))
                == MiniScreenTarget(windowNumber: 2, ownerPID: 20))
    }

    @Test("a touch on empty ground has no target, so it raises nothing")
    func emptyGroundHasNoTarget() {
        // Input: one outline over map points 0 to 100, and a touch at (300, 300). Expected: no target.
        let only = Self.outline(number: 1, pid: 10, frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let surface = MiniScreenSurface(outlines: [only], windows: [])
        #expect(surface.target(atMapPoint: CGPoint(x: 300, y: 300)) == nil)
    }

    @Test("a target with no window number is covered at every spot, so its swipe scrolls nothing")
    func targetWithoutNumberIsCovered() {
        // Input: an outline with no window number, and an empty window list. Expected: its target has no
        // number, and a spot is covered above it, because what lies above a window that cannot be found is
        // unknown (fail closed).
        let unnumbered = Self.outline(
            number: nil, pid: 30, frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let surface = MiniScreenSurface(outlines: [unnumbered], windows: [])
        let target = surface.target(atMapPoint: CGPoint(x: 10, y: 10))
        #expect(target == MiniScreenTarget(windowNumber: nil, ownerPID: 30))
        #expect(target.map { surface.isCovered(Self.spot, above: $0) } == true)
    }

    @Test("a window above the target covers the spot, and a window below the target does not")
    func windowAboveCoversAndBelowDoesNot() {
        // Input: window 7 in front of window 1, both over the spot. Expected: window 1 is covered, since 7
        // is above it, and window 7 is not covered, since 1 is below it.
        let windows = [
            Self.stacked(7, alpha: 1, clickThrough: false), Self.stacked(1, alpha: 1, clickThrough: false)
        ]
        let surface = MiniScreenSurface(outlines: [], windows: windows)
        #expect(surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 1, ownerPID: 10)))
        #expect(!surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 7, ownerPID: 10)))
    }

    @Test("a click-through window above the target does not cover the spot")
    func clickThroughWindowDoesNotCover() {
        // Input: window 7 above window 1, flagged click-through, over the spot. Expected: window 1 is not
        // covered.
        let windows = [
            Self.stacked(7, alpha: 1, clickThrough: true), Self.stacked(1, alpha: 1, clickThrough: false)
        ]
        let surface = MiniScreenSurface(outlines: [], windows: windows)
        #expect(!surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 1, ownerPID: 10)))
    }

    @Test("a window above the target that is nearly transparent does not cover the spot")
    func nearlyTransparentWindowDoesNotCover() {
        // Input: window 7 above window 1 with alpha 0.05, under the 0.1 covering threshold. Expected: window
        // 1 is not covered, because the overlay hides nothing that is behind it.
        let windows = [
            Self.stacked(7, alpha: 0.05, clickThrough: false), Self.stacked(1, alpha: 1, clickThrough: false)
        ]
        let surface = MiniScreenSurface(outlines: [], windows: windows)
        #expect(!surface.isCovered(Self.spot, above: MiniScreenTarget(windowNumber: 1, ownerPID: 10)))
    }

    @Test("make marks only the given numbers as click-through and keeps order, opacity and outlines")
    func makeMarksOnlyGivenNumbers() {
        // Input: reads for window 7 (alpha 0.5), a window with no number (alpha nil) and window 1 (alpha 1),
        // with only window 7 given as click-through. Expected: the stacking list has the same three windows
        // in the same order, window 7 click-through and the others not, the alphas kept, and the outlines
        // given are the outlines kept.
        let outlines = [Self.outline(number: 1, pid: 10, frame: CGRect(x: 0, y: 0, width: 100, height: 100))]
        let surface = MiniScreenSurface.make(
            outlines: outlines,
            reads: [Self.read(7, alpha: 0.5), Self.read(nil, alpha: nil), Self.read(1, alpha: 1)],
            clickThroughNumbers: [7])
        #expect(
            surface.windows == [
                StackedWindow(windowNumber: 7, bounds: Self.fullScreen, alpha: 0.5, isClickThrough: true),
                StackedWindow(windowNumber: nil, bounds: Self.fullScreen, alpha: nil, isClickThrough: false),
                StackedWindow(windowNumber: 1, bounds: Self.fullScreen, alpha: 1, isClickThrough: false)
            ])
        #expect(surface.outlines == outlines)
    }
}
