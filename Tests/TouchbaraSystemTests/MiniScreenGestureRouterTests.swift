import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Mini screen gesture router")
struct MiniScreenGestureRouterTests {
    /// The window the tests aim at: window 42 of process 99, as the fixtures list it.
    static let target = MiniScreenTarget(windowNumber: 42, ownerPID: 99)

    /// The screen point where a swipe's scroll is posted.
    static let spot = CGPoint(x: 120, y: 301)

    /// The bounds of window 42 in the list.
    static let bounds = CGRect(x: 10, y: 20, width: 300, height: 200)

    @Test("a tap that raises a listed window hands its number, bounds and owner to the raiser")
    func raiseHandsWindowToRaiser() {
        // Input: a raise of window 42 of process 99, which is listed at `bounds`, with Accessibility on.
        // Expected: the raiser is called once with those three values, and nothing is reported.
        let rig = RouterRig()
        rig.router.route(.raise(Self.target))
        #expect(rig.raiser.calls == [FakeRaiser.Call(windowNumber: 42, bounds: Self.bounds, ownerPID: 99)])
        #expect(rig.reports.lines.isEmpty)
    }

    @Test("a raise with Accessibility off raises nothing and says why")
    func raiseRefusedWithoutAccessibility() {
        // Input: a raise of a listed window with Accessibility off. Expected: the raiser is not called, and
        // the refusal is reported.
        let rig = RouterRig()
        rig.trust.isTrusted = false
        rig.router.route(.raise(Self.target))
        #expect(rig.raiser.calls.isEmpty)
        #expect(rig.reports.lines.count == 1)
    }

    @Test("a raise of a window that is not listed, or has no number, raises nothing")
    func raiseNeedsAListedNumber() {
        // Input: a raise of window 42 when the list is empty, and a raise of a target with no number.
        // Expected: the raiser is not called in either case, and each is reported.
        let rig = RouterRig(listed: false)
        rig.router.route(.raise(Self.target))
        rig.router.route(.raise(MiniScreenTarget(windowNumber: nil, ownerPID: 99)))
        #expect(rig.raiser.calls.isEmpty)
        #expect(rig.reports.lines.count == 2)
    }

    @Test("a raise the raiser refuses is reported with the reason it gave")
    func raiseFailureIsReported() {
        // Input: a raise whose raiser answers failed at the raise step. Expected: one report that names the
        // failure, and the report holds no window name.
        let rig = RouterRig()
        rig.raiser.outcome = .failed(.raise)
        rig.router.route(.raise(Self.target))
        #expect(rig.reports.lines.count == 1)
        #expect(rig.reports.lines.first?.contains("failed") == true)
    }

    @Test("a swipe that the session accepts begins at its spot, and its dot begins on the display")
    func acceptedSwipeBeginsTheDot() {
        // Input: a begin for window 42 at the spot, which the session accepts, with Accessibility on. Expected:
        // the session gets the target and the spot, and the dot begins on the display's frame.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        #expect(rig.session.begins == [FakeSwipeDriver.Begin(target: Self.target, spot: Self.spot)])
        #expect(rig.dot.log == ["begin"])
        #expect(rig.dot.frames == [MiniScreenFixtures.screen])
    }

    @Test("a swipe begun with Accessibility off is not begun, and says why")
    func swipeRefusedWithoutAccessibility() {
        // Input: a begin with Accessibility off. Expected: the session is not asked, the dot is not shown, and
        // the refusal is reported.
        let rig = RouterRig()
        rig.trust.isTrusted = false
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        #expect(rig.session.begins.isEmpty)
        #expect(rig.dot.log.isEmpty)
        #expect(rig.reports.lines.count == 1)
    }

    @Test("a begin the session turns down shows no dot, and a scroll after it is not sent")
    func turnedDownBeginShowsNothing() {
        // Input: a begin that the session answers false to, because a swipe is under way. Expected: no dot, and
        // a scroll that follows is not sent to the session, since no swipe was begun.
        let rig = RouterRig()
        rig.session.beginAccepts = false
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.dot.log.isEmpty)
        #expect(rig.session.scrolls.isEmpty)
    }

    @Test("a begin that throws is reported, shows no dot, and leaves no swipe open")
    func throwingBeginIsReported() {
        // Input: a begin that the session throws for (a spot that is not finite), then a scroll. Expected: the
        // error is reported, no dot is shown, and the scroll is not sent.
        let rig = RouterRig()
        rig.session.beginError = SystemError.refused("The pointer spot is not a point on the screen")
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.reports.lines.count == 1)
        #expect(rig.dot.log.isEmpty)
        #expect(rig.session.scrolls.isEmpty)
    }

    @Test("a scroll under way is sent to the session, and the dot follows the finger from the start")
    func scrollMovesTheDot() {
        // Input: a begin at the spot (120, 301), then a finger movement of 10 points up. Expected: the scroll
        // is sent with that movement, and the dot is followed to (120, 315): 24 points below the spot, moved
        // up by the 10 points the finger moved.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.scrolls == [CGVector(dx: 0, dy: -10)])
        #expect(rig.dot.log == ["begin", "follow"])
        #expect(rig.dot.centres == [CGPoint(x: 120, y: 315)])
    }

    @Test("the dot starts from the whole-point spot the pointer is posted at, not the fractional touch point")
    func dotStartsFromWholePointSpot() {
        // Input: a begin at the fractional spot (120.4, 300.6), which the events are posted at as (120, 301), then a
        // finger movement of 10 points up. Expected: the session gets the whole spot, and the dot is followed to
        // (120, 315), the same place as for the whole spot, so the dot sits on the pointer.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: CGPoint(x: 120.4, y: 300.6)))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.begins == [FakeSwipeDriver.Begin(target: Self.target, spot: Self.spot)])
        #expect(rig.dot.centres == [CGPoint(x: 120, y: 315)])
    }

    @Test("the dot's travel adds up over the scrolls, so it reaches the pointer after 24 points")
    func dotTravelAddsUp() {
        // Input: a begin at the spot (120, 301), then two finger movements of 10 and 14 points up. Expected:
        // after the second, the dot has travelled 24 points up, so it is on the pointer at (120, 301).
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -14)))
        #expect(rig.dot.centres.last == CGPoint(x: 120, y: 301))
    }

    @Test("a scroll with no swipe under way reaches nothing")
    func scrollWithoutSwipeReachesNothing() {
        // Input: a scroll with no begin before it. Expected: the session is not asked and the dot does nothing.
        let rig = RouterRig()
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.dot.log.isEmpty)
    }

    @Test("a scroll with Accessibility off ends the swipe, cancels the dot and scrolls nothing")
    func scrollWithoutAccessibilityEndsTheSwipe() {
        // Input: a begin, then Accessibility turned off, then a scroll. Expected: the session is asked to cancel
        // the swipe and not to scroll, the dot is cancelled, and the reason is reported.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.trust.isTrusted = false
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.dot.log == ["begin", "cancel"])
        #expect(rig.reports.lines.count == 1)
    }

    @Test("a scroll whose window has left the list ends the swipe, and the dot finishes")
    func scrollAfterWindowLeftEndsTheSwipe() {
        // Input: a begin, then the window list loses window 42, then a scroll. Expected: the session ends the
        // swipe without scrolling, the dot finishes, and a later scroll reaches nothing.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.windows.update([])
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.log == ["begin", "end"])
        #expect(rig.session.scrolls.isEmpty)
        #expect(rig.dot.log == ["begin", "finish"])
    }

    @Test("a scroll the session throws for is reported, cancels the dot, and ends the swipe")
    func throwingScrollEndsTheSwipe() {
        // Input: a begin, then a scroll the session throws for, then another scroll. Expected: the error is
        // reported, the dot is cancelled, and the second scroll is not sent, since the swipe is over.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.session.scrollError = SystemError.refused("The swipe's movement is not a number")
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        rig.session.scrollError = nil
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.reports.lines.count == 1)
        #expect(rig.dot.log == ["begin", "cancel"])
        #expect(rig.session.scrolls.count == 1)
    }

    @Test("an end ends the session's swipe and finishes the dot, and a later scroll reaches nothing")
    func endFinishesTheSwipe() {
        // Input: a begin, then an end, then a scroll. Expected: the session is asked to end, the dot finishes,
        // and the scroll is not sent.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.route(.endSwipe)
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.log == ["begin", "end"])
        #expect(rig.dot.log == ["begin", "finish"])
        #expect(rig.session.scrolls.isEmpty)
    }

    @Test("an end the session throws for is reported, and the dot is cancelled rather than finished")
    func throwingEndIsReported() {
        // Input: a begin, then an end that the session throws for. Expected: the error is reported and the dot
        // is cancelled.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.session.endError = SystemError.failed("Creating a scroll event")
        rig.router.route(.endSwipe)
        #expect(rig.reports.lines.count == 1)
        #expect(rig.dot.log == ["begin", "cancel"])
    }

    @Test("an end with no swipe under way asks nothing of the session or the dot")
    func endWithoutSwipeDoesNothing() {
        // Input: an end with no begin before it. Expected: the session and the dot are not touched.
        let rig = RouterRig()
        rig.router.route(.endSwipe)
        #expect(rig.session.log.isEmpty)
        #expect(rig.dot.log.isEmpty)
    }

    @Test("stopping a coast asks the session to stop it, and a failure is reported")
    func stopCoastIsForwarded() {
        // Input: a stop of the coast, then the same with the session throwing. Expected: the session is asked
        // to stop, and the failure is reported.
        let rig = RouterRig()
        rig.router.stopCoast()
        rig.session.stopCoastError = SystemError.failed("Creating a momentum event")
        rig.router.stopCoast()
        #expect(rig.session.log == ["stopCoast", "stopCoast"])
        #expect(rig.reports.lines.count == 1)
    }

    @Test(
        "cancelling a swipe cancels it in the session and cancels the dot, and does nothing when none is open"
    )
    func cancelSwipeEndsAnOpenSwipe() {
        // Input: a cancel with no swipe, then a begin and a cancel. Expected: nothing for the first cancel; for
        // the second the session is asked to cancel and the dot is cancelled.
        let rig = RouterRig()
        rig.router.cancelSwipe()
        #expect(rig.session.log.isEmpty)
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.cancelSwipe()
        #expect(rig.session.log == ["begin", "cancel"])
        #expect(rig.dot.log == ["begin", "cancel"])
    }

    @Test("the refresh check leaves a swipe whose window is still listed alone")
    func refreshKeepsSwipeWhileListed() {
        // Input: a begin, then the refresh check with window 42 still listed, then a scroll. Expected: the
        // session is asked to check its window, and the scroll still goes through.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.router.endIfTargetGone()
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.log == ["begin", "endIfTargetGone", "scroll"])
        #expect(rig.dot.log == ["begin", "follow"])
    }

    @Test("the refresh check finishes the dot of a swipe whose window has left the list")
    func refreshEndsSwipeWhoseWindowLeft() {
        // Input: a begin, then the window list loses window 42, then the refresh check. Expected: the session
        // is asked to check its window, the dot finishes, and a later scroll reaches nothing.
        let rig = RouterRig()
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.windows.update([])
        rig.router.endIfTargetGone()
        rig.router.route(.scroll(delta: CGVector(dx: 0, dy: -10)))
        #expect(rig.session.log == ["begin", "endIfTargetGone"])
        #expect(rig.dot.log == ["begin", "finish"])
        #expect(rig.session.scrolls.isEmpty)
    }

    @Test("a failure of the refresh check is reported")
    func refreshFailureIsReported() {
        // Input: the session throws from its refresh check. Expected: one report.
        let rig = RouterRig()
        rig.session.refreshError = SystemError.failed("Creating a scroll event")
        rig.router.route(.beginSwipe(target: Self.target, spot: Self.spot))
        rig.windows.update([])
        rig.router.endIfTargetGone()
        #expect(rig.reports.lines.count == 1)
    }

    @Test(
        "show, hide and resize are left to the controller and reach neither the session, the raiser nor the dot"
    )
    func panelCommandsAreNotRouted() {
        // Input: a show, a hide and a resize. Expected: the session, the raiser and the dot are all untouched.
        let rig = RouterRig()
        rig.router.route(.showMiniScreen)
        rig.router.route(.hideMiniScreen)
        rig.router.route(.resize(width: 300))
        #expect(rig.session.log.isEmpty)
        #expect(rig.raiser.calls.isEmpty)
        #expect(rig.dot.log.isEmpty)
    }
}
