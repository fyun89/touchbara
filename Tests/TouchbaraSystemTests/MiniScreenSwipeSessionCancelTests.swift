import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The cancel of one swipe. A cancel posts the swipe's one ended phase, in place of a lift's. It never coasts, even
/// when the swipe moved as fast as a flick, because a swipe cut short is not a lift. Times come from the trace's clock,
/// which each test sets, and the waits are run by hand. Nothing waits for real time.
@Suite("mini screen swipe session cancel")
struct MiniScreenSwipeSessionCancelTests {
    /// A swipe that is 2000 points a second down when it is cut short: 40 points down at time 0 and 40 more at
    /// 0.02 seconds. Its began phase has gone out.
    private func flickedDownSettledRig() throws -> Rig {
        let rig = try startedRig()
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        return rig
    }

    /// The momentum events the trace posted, in order.
    private func momentumEvents(_ trace: Trace) -> [CGEvent] {
        trace.events.filter { $0.getIntegerValueField(.scrollWheelEventMomentumPhase) != 0 }
    }

    @Test("a cancel of a fast swipe that has settled posts its ended phase and no momentum phase")
    func cancelOfSettledFlickPostsNoMomentum() throws {
        // Input: a flick down that has settled, then a cancel, then every wait runs. Expected: the ended phase goes
        // out after the two changes, and no momentum phase is posted. Control: the same flick lifted with end() does
        // coast, so the flick is real and the missing momentum is the cancel's doing.
        let cut = try flickedDownSettledRig()
        try cut.session.cancel()
        cut.trace.runWaitsUntilNoneIsLeft()
        #expect(cut.trace.entries == wholeSwipe("scroll changed 40", "scroll changed 40"))
        #expect(momentumEvents(cut.trace).isEmpty)
        #expect(!cut.session.isActive)

        let lifted = try flickedDownSettledRig()
        try lifted.session.end()
        #expect(!momentumEvents(lifted.trace).isEmpty)
    }

    @Test("a cancel of a fast swipe posts its ended phase and no momentum phase, at once")
    func cancelOfFlickPostsNoMomentumAtOnce() throws {
        // Input: a flick down whose two changes have gone out, then a cancel, with no wait between them. Expected: the
        // ended phase goes out at once, after the two changes, and no momentum phase is posted, even once the
        // scheduled work runs. Control: the same flick lifted with end() does coast.
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.cancel()
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40", "scroll changed 40"))
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(momentumEvents(rig.trace).isEmpty)
        #expect(!rig.session.isActive)

        let lifted = Rig()
        try lifted.session.begin(target: target, spot: spot)
        lifted.trace.time = 0
        try lifted.session.scroll(by: CGVector(dx: 0, dy: 40))
        lifted.trace.time = 0.02
        try lifted.session.scroll(by: CGVector(dx: 0, dy: 40))
        try lifted.session.end()
        lifted.trace.runWaitsUntilNoneIsLeft()
        #expect(!momentumEvents(lifted.trace).isEmpty)
    }

    @Test("a cancel with no swipe under way posts nothing and schedules no wait")
    func cancelWithNoSwipeDoesNothing() throws {
        // Input: a cancel on a fresh session. Expected: nothing is posted, no wait is scheduled, and the session is
        // not active.
        let rig = Rig()
        try rig.session.cancel()
        #expect(rig.trace.entries.isEmpty)
        #expect(rig.trace.requestedDelays.isEmpty)
        #expect(!rig.session.isActive)
    }

    @Test("a cancel after a lift posts nothing more, since the lift has already ended the swipe")
    func cancelAfterLiftPostsNothingMore() throws {
        // Input: a settled swipe with no movement is lifted, then cancelled. Expected: the lift posts the ended phase,
        // and the cancel adds nothing to the trace.
        let rig = try startedRig()
        try rig.session.end()
        try rig.session.cancel()
        #expect(rig.trace.entries == wholeSwipe())
    }

    @Test("a swipe can begin again after a cancel, as it can after a lift")
    func swipeBeginsAgainAfterCancel() throws {
        // Input: a settled swipe is cancelled, then a new swipe begins on the same target. Expected: the session is
        // idle after the cancel, and the new begin is accepted. Why: a cancel must leave the session free, not stuck.
        let rig = try startedRig()
        try rig.session.cancel()
        #expect(!rig.session.isActive)
        let begun = try rig.session.begin(target: target, spot: spot)
        #expect(begun)
        #expect(rig.session.isActive)
    }
}
