import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Dock on the main screen")
struct DockEnvironmentReaderTests {
    /// The main display in top-left-origin points: 1736 by 1133, the screen of the bug report.
    static let screen = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// Whether a Dock with `rect` counts as on the main screen.
    static func onScreen(_ rect: CGRect) -> Bool {
        DockEnvironmentReader.isOnScreen(dockRect: rect, screen: screen)
    }

    @Test("an auto-hidden Dock with no height on the bottom edge counts as on the main screen")
    func autohiddenDockOnBottomEdgeCounts() {
        // Input: the rect the Dock reported on that screen, {417, 1133, 902, 0}; its middle is on the bottom edge.
        // Expected: on the main screen. The bottom edge used to be excluded, so no row was ever reserved.
        #expect(DockEnvironmentReaderTests.onScreen(CGRect(x: 417, y: 1133, width: 902, height: 0)))
    }

    @Test("a visible Dock at the bottom of the main screen counts as on the main screen")
    func visibleBottomDockCounts() {
        // Input: a 60 point tall Dock on the bottom edge. Expected: on the main screen.
        #expect(DockEnvironmentReaderTests.onScreen(CGRect(x: 417, y: 1073, width: 902, height: 60)))
    }

    @Test("a middle on the left or right edge counts as on the main screen")
    func leftAndRightEdgesCount() {
        // Input: two zero-height rects whose middles sit on x = 0 and on x = 1736, at mid height. Expected: both on
        // the main screen.
        #expect(DockEnvironmentReaderTests.onScreen(CGRect(x: -100, y: 500, width: 200, height: 0)))
        #expect(DockEnvironmentReaderTests.onScreen(CGRect(x: 1636, y: 500, width: 200, height: 0)))
    }

    @Test("a Dock on a display to the right is not on the main screen")
    func dockOnDisplayToTheRightIsNotOnMainScreen() {
        // Input: a zero-height rect starting at the right edge (x = 1736), on the bottom line. Expected: not on the
        // main screen, because its middle is 451 points past the right edge.
        #expect(!DockEnvironmentReaderTests.onScreen(CGRect(x: 1736, y: 1133, width: 902, height: 0)))
    }

    @Test("a Dock on a display to the left is not on the main screen")
    func dockOnDisplayToTheLeftIsNotOnMainScreen() {
        // Input: a zero-height rect ending at x = 0, on the bottom line. Expected: not on the main screen, because its
        // middle is left of x = 0.
        #expect(!DockEnvironmentReaderTests.onScreen(CGRect(x: -902, y: 1133, width: 902, height: 0)))
    }

    @Test("a Dock on a display below the main screen is not on the main screen")
    func dockOnDisplayBelowIsNotOnMainScreen() {
        // Input: a zero-height rect on the bottom edge of a display below the main one, at y = 2266. Expected: not on
        // the main screen, because its middle is below y = 1133.
        #expect(!DockEnvironmentReaderTests.onScreen(CGRect(x: 417, y: 2266, width: 902, height: 0)))
    }

    @Test("a Dock on a display stacked above the main screen is not on the main screen")
    func dockOnDisplayAboveIsNotOnMainScreen() {
        // Input: a zero-height rect on the bottom edge of a display above the main one, so at y = 0, the main screen's
        // top edge. Expected: not on the main screen, because the top edge does not count.
        #expect(!DockEnvironmentReaderTests.onScreen(CGRect(x: 417, y: 0, width: 902, height: 0)))
    }

    @Test("the observed rect is on the main screen, and the planner then plans the full-width strip for it")
    func observedRectGetsStripFromPlanner() {
        // Input: the observed rect, checked against the screen, then planned for an auto-hidden bottom Dock with a
        // 40 point bar. Expected: on the main screen, and the planner saves the observed rect and applies the strip.
        let observed = CGRect(x: 417, y: 1133, width: 902, height: 0)
        let environment = DockEnvironment(
            edge: .bottom, autohide: true,
            isOnMainScreen: DockEnvironmentReaderTests.onScreen(observed),
            screenFrame: DockEnvironmentReaderTests.screen)
        let step = ReservationPlanner.plan(
            current: DockRect(rect: observed, reason: 5), record: nil, barHeight: 40,
            environment: environment)
        let original = DockRect(rect: observed, reason: 5)
        let applied = DockRect(rect: CGRect(x: 0, y: 1093, width: 1736, height: 40), reason: 5)
        #expect(step == .saveAndApply(original: original, applied: applied))
    }
}
