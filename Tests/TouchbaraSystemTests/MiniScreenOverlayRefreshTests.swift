import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The refresh gives the touch surface the display frames the environment reads, so the covering rule can skip a
/// full-display overlay at the Dock's window level or above. Each test states its input, its expected result and why.
@Suite("Mini screen refresh and full-display overlays")
struct MiniScreenOverlayRefreshTests {
    /// The built-in display: 1736 by 1133 points, at the origin.
    static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// A spot inside the front app window, and clear of the bar.
    static let spot = CGPoint(x: 300, y: 300)

    /// The front app window (number 1973, owned by process 10), which the overlay above it would cover.
    static let target = MiniScreenTarget(windowNumber: 1973, ownerPID: 10)

    /// The window list: an overlay at layer 26 over the built-in display, above the front app window at layer 0.
    static let reads: [MiniScreenWindowRead] = [
        MiniScreenFixtures.read(number: 17, pid: 1, layer: 26, bounds: display, alpha: 1),
        MiniScreenFixtures.read(
            number: 1973, pid: 10, layer: 0, bounds: CGRect(x: 17, y: 71, width: 1736, height: 1002), alpha: 1
        )
    ]

    /// A started coordinator whose environment reads `reads` and `displayFrames`, with the panel shown on the
    /// built-in display. Returns its presenter, which records the surface of each refresh.
    static func startedPresenter(displayFrames: [CGRect]) -> FakePresenter {
        let presenter = FakePresenter()
        let windows = MiniScreenWindowList()
        let router = MiniScreenGestureRouter(
            raiser: FakeRaiser(), session: FakeSwipeDriver(), dot: FakeDot(), windows: windows,
            isTrusted: { true }, dotLead: 24, report: { _ in })
        let environment = MiniScreenEnvironment(
            windowReads: { Self.reads }, regularApps: { [10: "Mail"] }, frontmostPID: { 10 }, ownPID: 77,
            isTrusted: { true }, clickThroughNumbers: { [] }, displayFrames: { displayFrames })
        let coordinator = MiniScreenCoordinator(
            store: MemoryPreferenceStore(), presenter: presenter, timer: FakeRefreshTimer(), router: router,
            windows: windows, environment: environment, gap: 6)
        coordinator.setBar(MiniScreenFixtures.bar)
        coordinator.start()
        return presenter
    }

    @Test(
        "a refresh gives the touch surface the display frames, so the overlay above the target does not cover"
    )
    func refreshPassesDisplayFramesToTheSurface() {
        // Input: the overlay at layer 26 over the built-in display, above the front app window; the environment reads
        // the built-in display as its one display frame; the panel's first refresh. Expected: the surface the
        // presenter gets does not cover the spot in the front app window. Why: the refresh is where the display frames
        // reach the covering rule.
        let presenter = Self.startedPresenter(displayFrames: [Self.display])
        #expect(presenter.outlineShows.last?.surface.isCovered(Self.spot, above: Self.target) == false)
    }

    @Test("a refresh given no display frames still lets the overlay cover the target")
    func refreshWithoutDisplayFramesKeepsTheOverlay() {
        // Input: the same window list, with the environment reading no display frames. Expected: the spot is covered,
        // since no window is an overlay without a display to hold. Why: this control shows that the display frames
        // alone make the difference in the test above.
        let presenter = Self.startedPresenter(displayFrames: [])
        #expect(presenter.outlineShows.last?.surface.isCovered(Self.spot, above: Self.target) == true)
    }
}
