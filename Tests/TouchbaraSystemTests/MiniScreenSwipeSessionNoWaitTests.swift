import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The swipe session with no settle wait. The panel no longer goes click-through, so nothing waits for the window
/// server to settle: a swipe posts as it arrives, and no wait is ever requested for it. The stop that answers
/// whether it stopped a coast is covered here for a session with no coast. Driven by the fakes of the swipe session
/// world, and nothing posts an event.
@Suite("mini screen swipe session with no settle wait")
struct MiniScreenSwipeSessionNoWaitTests {
    @Test("a swipe with a slow lift requests no wait at all")
    func slowSwipeRequestsNoWait() throws {
        // Input: a swipe begins, 40 points of scroll go out, and the finger lifts with both moves at time 0, so the
        // lift is not fast enough to coast. Expected: the whole swipe is posted in order, and no wait is requested.
        // Why: nothing has to settle before the swipe's events go out.
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40"))
        #expect(rig.trace.requestedDelays.isEmpty)
    }

    @Test("a stop with no coast under way answers false and posts nothing")
    func stopWithNoCoastAnswersFalse() throws {
        // Input: a slow swipe ends with no coast, then the stop is called. Expected: false, and nothing more is
        // posted. Why: the answer tells the touch that it stopped no coast, so its tap may raise the window.
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        let before = rig.trace.entries
        let stopped = try rig.session.stopCoast()
        #expect(stopped == false)
        #expect(rig.trace.entries == before)
    }
}
