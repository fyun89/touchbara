import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Mini screen gesture router reports")
struct MiniScreenGestureRouterReportTests {
    /// The window the tests aim at: window 42 of process 99, as the fixtures list it.
    static let target = MiniScreenTarget(windowNumber: 42, ownerPID: 99)

    /// The screen point where a swipe's scroll is posted.
    static let spot = CGPoint(x: 120, y: 301)

    @Test("a raise the raiser refuses for lack of trust is reported with that reason")
    func raiseRefusedAsNotTrustedIsReported() {
        // Input: a raise of listed window 42 that the raiser answers with notTrusted. Expected: the raiser is called
        // once, and the report is the Accessibility reason, which names no window.
        let rig = RouterRig()
        rig.raiser.outcome = .notTrusted
        rig.router.route(.raise(Self.target))
        #expect(rig.raiser.calls.count == 1)
        #expect(rig.reports.lines == ["Accessibility is off, so the window was not raised"])
    }

    @Test("a raise whose app did not answer in time is reported with that reason")
    func raiseRefusedAsAppPausedIsReported() {
        // Input: a raise of listed window 42 that the raiser answers with appPaused. Expected: the raiser is called
        // once, and the report says the app did not answer in time.
        let rig = RouterRig()
        rig.raiser.outcome = .appPaused
        rig.router.route(.raise(Self.target))
        #expect(rig.raiser.calls.count == 1)
        #expect(rig.reports.lines == ["The app did not answer in time, so its window was not raised"])
    }

    @Test("a raise that finds no matching window of its app is reported with that reason")
    func raiseRefusedAsNoMatchingWindowIsReported() {
        // Input: a raise of listed window 42 that the raiser answers with noMatchingWindow. Expected: the raiser is
        // called once, and the report says no window of the app matched.
        let rig = RouterRig()
        rig.raiser.outcome = .noMatchingWindow
        rig.router.route(.raise(Self.target))
        #expect(rig.raiser.calls.count == 1)
        #expect(rig.reports.lines == ["No window of the app matched, so nothing was raised"])
    }

    @Test("a cancelled swipe whose cancel the session refuses is reported, and its dot is cancelled")
    func cancelReportsAFailedEnd() {
        // Input: a begin that the session accepts, then a cancel while the session refuses to cancel. Expected: the
        // session is asked to cancel, the dot is cancelled, and one failure is reported.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.session.cancelError = SystemError.refused("The swipe could not cancel")
        rig.router.cancelSwipe()
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.dot.log.last == "cancel")
        #expect(rig.reports.lines.count == 1)
        #expect(rig.reports.lines.first?.hasPrefix("Ending the swipe failed") == true)
    }

    @Test("a swipe stopped by lost trust reports a failed cancel as well, and before the stop")
    func untrustedScrollReportsAFailedEnd() {
        // Input: a begin with Accessibility on, then Accessibility off and a scroll, while the session refuses to
        // cancel. Expected: no movement is sent, the session is still asked to cancel, the dot is cancelled, and the
        // failed cancel is reported before the stop.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.trust.isTrusted = false
        rig.session.cancelError = SystemError.refused("The swipe could not cancel")
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.dot.log.last == "cancel")
        #expect(rig.reports.lines.count == 2)
        #expect(rig.reports.lines.last == "Accessibility is off, so the swipe stopped")
    }

    @Test("a swipe on a target with no window number ends at its first scroll, since no list holds it")
    func targetWithoutNumberEndsAtFirstScroll() {
        // Input: a begin on a target with no window number, which the session accepts, then a scroll. Expected: the
        // movement is not sent, the session is asked to end, and the dot is finished.
        let rig = RouterRig()
        rig.router.route(
            .beginSwipe(target: MiniScreenTarget(windowNumber: nil, ownerPID: 99), spot: Self.spot))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.session.log == ["begin", "end"])
        #expect(rig.dot.log.last == "finish")
    }
}
