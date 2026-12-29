import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The router driving the real swipe session, on the trace of the swipe tests, so the events that would be posted are
/// checked in order. Nothing is posted: the trace records them.
@Suite("Mini screen gesture router with the real swipe session")
struct MiniScreenGestureRouterSessionTests {
    /// The window the swipe aims at, as the trace lists it.
    static let aim = MiniScreenTarget(windowNumber: 42, ownerPID: 99)

    /// The screen point where the swipe begins.
    static let start = CGPoint(x: 120, y: 301)

    /// A router over a fresh trace and session, with window 42 listed in both the trace and the window list.
    final class Harness {
        let rig: Rig
        let windows: MiniScreenWindowList
        let trust: TrustFlag
        let router: MiniScreenGestureRouter

        init() {
            let rig = Rig(listed: [42])
            let windows = MiniScreenWindowList()
            windows.update([MiniScreenFixtures.read(number: 42, pid: 99)])
            let trust = TrustFlag()
            self.rig = rig
            self.windows = windows
            self.trust = trust
            router = MiniScreenGestureRouter(
                raiser: FakeRaiser(), session: rig.session, dot: FakeDot(), windows: windows,
                isTrusted: { trust.isTrusted }, dotLead: 24, report: { _ in })
        }
    }

    @Test("a routed swipe posts its pointer move and scroll phases through the session, in order")
    func routedSwipePostsInOrder() {
        // Input: a begin at the spot, a finger movement of 10 points up, and the lift. Expected: the trace is the whole
        // swipe: the pointer move, the began phase, the changed phase of minus 10 pixels (the finger's own movement, as
        // natural scrolling passes it through), and the ended phase.
        let harness = Harness()
        harness.router.route(.beginSwipe(target: Self.aim, spot: Self.start))
        harness.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        harness.router.route(.endSwipe)
        #expect(harness.rig.trace.entries == wholeSwipe("scroll changed -10"))
    }

    @Test("a swipe whose window leaves the list ends with its ended phase, and posts no later change")
    func windowLeavingEndsTheSwipe() {
        // Input: a begin, then the window leaves both lists, then a scroll. Expected: the trace ends the swipe at once:
        // the pointer move, the began phase, the ended phase, and no changed phase.
        let harness = Harness()
        harness.router.route(.beginSwipe(target: Self.aim, spot: Self.start))
        harness.rig.trace.listed = []
        harness.windows.update([])
        harness.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(harness.rig.trace.entries == ["move", "scroll began 0", "scroll ended 0"])
    }

    @Test("a swipe that loses Accessibility mid-way ends with its ended phase, and posts no later change")
    func lostAccessibilityEndsTheSwipe() {
        // Input: a begin, then Accessibility turned off, then a scroll. Expected: the router ends the swipe, so the
        // trace stops at its ended phase, with no changed phase.
        let harness = Harness()
        harness.router.route(.beginSwipe(target: Self.aim, spot: Self.start))
        harness.trust.isTrusted = false
        harness.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(harness.rig.trace.entries == ["move", "scroll began 0", "scroll ended 0"])
    }
}
