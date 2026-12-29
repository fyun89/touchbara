import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The swipe session, driven by fakes only: every post and wait is recorded in order.
/// Nothing posts, raises or waits for real time.
@Suite("mini screen swipe session")
struct MiniScreenSwipeSessionTests {
    /// Input: a swipe begins on a listed window. Expected: true, and the move and began phase have gone out at
    /// once, with no settle wait scheduled. Why: the panel no longer goes click-through, so nothing has to
    /// settle first.
    @Test("a swipe posts its move and began phase at once, with no settle wait")
    func beginPostsTheMoveAndBeganPhaseAtOnce() throws {
        let rig = Rig()
        let started = try rig.session.begin(target: target, spot: spot)
        #expect(started)
        #expect(rig.trace.entries == ["move", "scroll began 0"])
        #expect(rig.trace.requestedDelays.isEmpty)
        #expect(rig.session.isActive)
        #expect(rig.trace.events.map(\.location) == [spot, spot])
    }

    /// Input: a swipe begins, then two moves, 40 down then 10 up, with no wait. Expected: the changes go out at once,
    /// in arrival order, straight after the began phase. Why: nothing waits, so each change posts as it arrives.
    @Test("scrolls after the began phase post at once, in arrival order")
    func scrollsAfterBeganPostAtOnceInOrder() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.scroll(by: CGVector(dx: 0, dy: -10))
        #expect(
            rig.trace.entries == [
                "move", "scroll began 0", "scroll changed 40", "scroll changed -10"
            ])
    }

    /// Input: after the began phase, 5 points across and 25 down (+25) or up (-25). Expected: one vertical change
    /// of +25 or -25, and in the same event a horizontal change of +5, each with the sign of its movement. Why:
    /// sideways movement scrolls too, with both axes in one event. Both axes pass their movement on unchanged,
    /// so the content follows the finger (natural scrolling).
    @Test(
        "a finger's vertical movement posts the change that makes the content follow the finger",
        arguments: zip([CGFloat(25), -25], [Int32(25), -25]))
    func fingerMovementPostsItsVerticalChange(movement: CGFloat, expected: Int32) throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 5, dy: movement))
        let change = try #require(rig.trace.events.last)
        #expect(rig.trace.entries.last == "scroll changed \(expected)")
        #expect(change.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == Int64(expected))
        #expect(change.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 5)
    }

    /// Input: after the began phase, two 0.6 point moves, down or up. Expected: the first posts nothing.
    /// The second posts one pixel, plus for down and minus for up. Why: the 0.2 point left over is carried.
    @Test("a movement that is not a whole pixel is carried into the next change", arguments: [0.6, -0.6])
    func subPixelMovementIsCarriedForward(step: CGFloat) throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 0, dy: step))
        #expect(rig.trace.entries.last == "scroll began 0")
        try rig.session.scroll(by: CGVector(dx: 0, dy: step))
        #expect(rig.trace.entries.last == (step > 0 ? "scroll changed 1" : "scroll changed -1"))
    }

    /// Input: after the began phase, one movement of 1e12 points down. Expected: one change, at the field's upper
    /// limit, Int32.max. Why: a value outside the event field must not trap and crash the app.
    @Test("a movement too large for one event is clamped to the event field, not trapped")
    func hugeMovementIsClamped() throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 0, dy: 1e12))
        #expect(rig.trace.entries.last == "scroll changed \(Int32.max)")
    }

    /// Input: after the began phase, 40 points down, then the end. Expected: the ended phase goes out at the spot,
    /// and the swipe is no longer active. Why: the end closes the scroll that the window server has open.
    @Test("the end posts the ended phase at the spot")
    func endPostsTheEnd() throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40"))
        #expect(rig.trace.events.last?.location == spot)
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begins, 40 points of scroll arrive, and the finger lifts, with no wait between them. Expected:
    /// the whole swipe goes out in order at once, and the swipe is over. Why: a quick swipe is complete as soon as
    /// it lifts, so nothing is held back for a wait.
    @Test("a lift straight after begin posts the whole swipe in order, at once")
    func liftStraightAfterBeginPostsTheWholeSwipe() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40"))
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begins and ends, then a scroll, a window check and a second end arrive. Expected: nothing more
    /// is posted. Why: an ended swipe stays ended, so late events post nothing.
    @Test("nothing is posted after the end, whatever arrives next")
    func nothingIsPostedAfterTheEnd() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        try rig.session.end()
        try rig.session.scroll(by: CGVector(dx: 0, dy: 60))
        #expect(rig.trace.entries == wholeSwipe())
        try rig.session.end()
        rig.trace.listed = []
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.endIfTargetGone()
        #expect(rig.trace.entries == wholeSwipe())
    }

    /// Input: a touch moves 10 map points down, past the 4 point threshold, then is cancelled.
    /// Expected: the cancel ends the swipe like a lift does. Why: a cancelled touch must not leave a scroll open.
    @Test("a cancelled touch ends the swipe the same way a lift does")
    func cancelledTouchEndsTheSwipe() throws {
        let rig = Rig()
        let projection = try #require(MiniScreenProjection(display: display, mapWidth: 260))
        var rule = MiniScreenTouchRule(projection: projection, threshold: 4)
        let surface = StubSurface(hit: target)
        _ = rule.began(at: CGPoint(x: 10, y: 10), on: surface)
        try apply(rule.moved(to: CGPoint(x: 10, y: 20), on: surface), to: rig.session)
        try apply(rule.cancelled(), to: rig.session)
        #expect(rig.trace.entries == wholeSwipe("scroll changed 66"))
    }

    /// Input: after the began phase, a NaN scroll. Expected: the end goes out, then a refusal.
    /// Why: an error must not leave a scroll gesture open.
    @Test("an error while scrolling ends the swipe before the error is thrown")
    func errorWhileScrollingEndsTheSwipe() throws {
        let rig = try startedRig()
        let error = try #require(throws: SystemError.self) {
            try rig.session.scroll(by: CGVector(dx: 0, dy: CGFloat.nan))
        }
        guard case .refused = error else {
            Issue.record("a movement that is not a number should be refused, got \(error)")
            return
        }
        #expect(rig.trace.entries == wholeSwipe())
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begins, then an infinite movement arrives. Expected: a refusal, after the ended phase has gone
    /// out, and the swipe is no longer active. Why: the began phase is open at the window server, so the error must
    /// close it.
    @Test("an error after begin ends the swipe with its ended phase, and posts nothing more")
    func errorAfterBeginEndsTheSwipe() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        let error = try #require(throws: SystemError.self) {
            try rig.session.scroll(by: CGVector(dx: 0, dy: CGFloat.infinity))
        }
        guard case .refused = error else {
            Issue.record("a movement that is infinite should be refused, got \(error)")
            return
        }
        #expect(rig.trace.entries == wholeSwipe())
        #expect(!rig.session.isActive)
    }

    /// Input: a spot that is not finite, in three forms. Expected: a refusal, and nothing happens at all.
    /// Why: a bad spot must not move the pointer or start a swipe.
    @Test(
        "a spot that is not finite is refused, and nothing starts",
        arguments: [
            CGPoint(x: CGFloat.nan, y: 0), CGPoint(x: 0, y: CGFloat.infinity),
            CGPoint(x: -CGFloat.infinity, y: CGFloat.nan)
        ])
    func nonFiniteSpotStartsNothing(badSpot: CGPoint) throws {
        let rig = Rig()
        let error = try #require(throws: SystemError.self) {
            _ = try rig.session.begin(target: target, spot: badSpot)
        }
        guard case .refused = error else {
            Issue.record("a spot that is not finite should be refused, got \(error)")
            return
        }
        #expect(rig.trace.entries.isEmpty)
        #expect(rig.trace.requestedDelays.isEmpty)
        #expect(!rig.session.isActive)
    }
}
