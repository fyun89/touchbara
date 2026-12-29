import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The router's cancel. The `.cancelSwipe` command and the two paths the router cuts a swipe short on ask the session
/// to cancel, not to end, so a swipe cut short never coasts. A lift, `.endSwipe`, still asks the session to end.
@Suite("Mini screen gesture router cancel")
struct MiniScreenGestureRouterCancelTests {
    /// The window the tests aim at: window 42 of process 99, as the fixtures list it.
    static let target = MiniScreenTarget(windowNumber: 42, ownerPID: 99)

    /// The screen point where a swipe's scroll is posted.
    static let spot = CGPoint(x: 120, y: 301)

    @Test("a cancelSwipe command asks the session to cancel, not end, and finishes the dot as a lift does")
    func cancelSwipeCommandAsksForCancel() {
        // Input: a begin, then a cancelSwipe command. Expected: the session is asked to cancel and not to end, the
        // dot finishes as it does for a lift, and nothing is reported. Why: a swipe cut short ends without a coast.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.cancelSwipe)
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.dot.log == ["begin", "finish"])
        #expect(rig.reports.lines.isEmpty)
    }

    @Test("a scroll after a cancelSwipe command reaches nothing, since the swipe is over")
    func scrollAfterCancelSwipeCommandReachesNothing() {
        // Input: a begin, a cancelSwipe command, then a scroll. Expected: the scroll is not sent to the session, and
        // the session is never asked to scroll.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.cancelSwipe)
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.session.log == ["begin", "cancel"])
    }

    @Test("a cancelSwipe command the session throws for is reported, and the dot is cancelled, not finished")
    func throwingCancelSwipeCommandIsReported() {
        // Input: a begin, then a cancelSwipe command that the session throws for. Expected: one failure is reported,
        // and the dot is cancelled, as it is for a lift that fails.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.session.cancelError = SystemError.failed("Creating a scroll event")
        rig.router.route(.cancelSwipe)
        #expect(rig.reports.lines.count == 1)
        #expect(rig.dot.log == ["begin", "cancel"])
    }

    @Test("a cancelSwipe command with no swipe under way asks nothing of the session or the dot")
    func cancelSwipeCommandWithoutSwipeDoesNothing() {
        // Input: a cancelSwipe command with no begin before it. Expected: the session and the dot are not touched.
        let rig = RouterRig()
        rig.router.route(.cancelSwipe)
        #expect(rig.session.log.isEmpty)
        #expect(rig.dot.log.isEmpty)
    }

    @Test("an endSwipe command still asks the session to end, so a lift keeps its flick check")
    func endSwipeCommandStillAsksForEnd() {
        // Input: a begin, then an endSwipe command. Expected: the session is asked to end and not to cancel, and the
        // dot finishes. Why: only a swipe cut short is cancelled, and a lift must still reach the flick check in end().
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.endSwipe)
        #expect(rig.session.log == ["begin", "end"])
        #expect(rig.dot.log == ["begin", "finish"])
    }

    @Test("the router's own cancelSwipe asks the session to cancel, not end, and cancels the dot")
    func ownCancelSwipeAsksForCancel() {
        // Input: a begin, then the router's own cancel, which the coordinator calls when a touch is cancelled or the
        // mini screen stops. Expected: the session is asked to cancel, and the dot is cancelled.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.cancelSwipe()
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.dot.log == ["begin", "cancel"])
    }

    @Test("a failed cancel from the router's own cancelSwipe is reported, and the dot is still cancelled")
    func ownCancelSwipeReportsAFailedCancel() {
        // Input: a begin, then the router's own cancel while the session throws for its cancel. Expected: the session
        // is asked to cancel, the dot is cancelled, and one failure is reported.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.session.cancelError = SystemError.refused("The swipe could not cancel")
        rig.router.cancelSwipe()
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.dot.log.last == "cancel")
        #expect(rig.reports.lines.count == 1)
    }

    @Test("a scroll with Accessibility off stops the swipe through the session's cancel, and cancels the dot")
    func untrustedScrollAsksForCancel() {
        // Input: a begin, then Accessibility turned off and a scroll. Expected: the session is asked to cancel and not
        // to scroll, the dot is cancelled, and the stop is the one report. Why: the swipe is cut short, so it must not
        // coast.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.trust.isTrusted = false
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.dot.log == ["begin", "cancel"])
        #expect(rig.reports.lines == ["Accessibility is off, so the swipe stopped"])
    }

    @Test("a failed cancel on the Accessibility-off stop is reported, and the stop is reported after it")
    func untrustedScrollReportsAFailedCancel() {
        // Input: a begin, then Accessibility off and a scroll, while the session throws for its cancel. Expected: the
        // failed cancel is reported before the stop, no movement is sent, and the dot is cancelled.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.trust.isTrusted = false
        rig.session.cancelError = SystemError.refused("The swipe could not cancel")
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.dot.log.last == "cancel")
        #expect(rig.reports.lines.count == 2)
        #expect(rig.reports.lines.last == "Accessibility is off, so the swipe stopped")
    }
}
