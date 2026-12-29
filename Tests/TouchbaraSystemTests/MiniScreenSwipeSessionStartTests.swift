import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The swipe session at its start and at the window check: refused begins, a second begin, a closed window, an earlier
/// swipe that closes before a later one begins, and the marks and spots of the posted events.
@Suite("mini screen swipe session start and window")
struct MiniScreenSwipeSessionStartTests {
    /// Input: no window number, or a window not listed. Expected: the call answers false, and nothing starts.
    /// Why: a window the session cannot find has nothing it may scroll, so it fails closed.
    @Test(
        "a target with no window number, or one not on the window list, starts nothing",
        arguments: [
            MiniScreenTarget(windowNumber: nil, ownerPID: 99), MiniScreenTarget(windowNumber: 7, ownerPID: 99)
        ])
    func unlistedTargetStartsNothing(unlisted: MiniScreenTarget) throws {
        let rig = Rig()
        let started = try rig.session.begin(target: unlisted, spot: spot)
        #expect(!started)
        #expect(rig.trace.entries.isEmpty)
        #expect(rig.trace.requestedDelays.isEmpty)
    }

    /// Input: a second begin during a swipe. Expected: false, the first swipe's move and began phase out once, and no
    /// wait scheduled. Why: two swipes must never interleave their events.
    @Test("a second begin while a swipe is under way starts nothing")
    func secondBeginWhileSwipingStartsNothing() throws {
        let rig = Rig()
        let first = try rig.session.begin(target: target, spot: spot)
        #expect(first)
        let second = try rig.session.begin(target: target, spot: spot)
        #expect(!second)
        #expect(rig.trace.entries == ["move", "scroll began 0"])
        #expect(rig.trace.requestedDelays.isEmpty)
    }

    /// Input: after the began phase, the window closes, then a scroll or window check. Expected: the swipe ends
    /// with its end phase. Why: a window that closes ends its swipe at rest.
    @Test("a closed window ends the swipe, found by a scroll or the window check", arguments: [true, false])
    func closedWindowEndsTheSwipe(byScroll: Bool) throws {
        let rig = try startedRig()
        rig.trace.listed = []
        if byScroll {
            try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        } else {
            try rig.session.endIfTargetGone()
        }
        #expect(rig.trace.entries == wholeSwipe())
        #expect(!rig.session.isActive)
    }

    /// Input: after the began phase, the window check runs while the window is listed. Expected: nothing changes.
    /// Why: the check must end a swipe only when its window has gone.
    @Test("endIfTargetGone changes nothing while the window is still listed")
    func endIfTargetGoneWaitsWhileListed() throws {
        let rig = try startedRig()
        try rig.session.endIfTargetGone()
        #expect(rig.trace.entries == ["move", "scroll began 0"])
        #expect(rig.session.isActive)
    }

    /// Input: a swipe begins, then its window closes and the window check runs. Expected: the check ends the
    /// swipe with its ended phase, after the began phase, and nothing more is posted. Why: a window that is gone
    /// must not keep its swipe open.
    @Test("a target that leaves right after begin ends the swipe with its ended phase")
    func targetLeavingAfterBeginEndsTheSwipe() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        rig.trace.listed = []
        try rig.session.endIfTargetGone()
        #expect(rig.trace.entries == wholeSwipe())
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begins, a scroll fails with a movement that is not a number, and a later swipe begins. Expected:
    /// the earlier swipe's began phase and ended phase go out, then the later swipe's move and began phase. Why: the
    /// earlier swipe must close before the later one opens, so nothing of it posts into the later one.
    @Test("an earlier swipe closes before a later swipe begins, and posts nothing into it")
    func earlierSwipeClosesBeforeALaterOneBegins() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        _ = try #require(throws: SystemError.self) {
            try rig.session.scroll(by: CGVector(dx: 0, dy: CGFloat.nan))
        }
        let later = try rig.session.begin(target: target, spot: spot)
        #expect(later)
        #expect(
            rig.trace.entries == [
                "move", "scroll began 0", "scroll ended 0", "move", "scroll began 0"
            ])
    }

    /// Input: a whole swipe, with a scroll and the end. Expected: every event carries the mark, at the spot.
    /// Why: the mini screen ignores its own marked events, so each event must carry the mark.
    @Test("every posted event carries the mini screen's mark and sits at the spot")
    func everyPostedEventCarriesTheMarkAndTheSpot() throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        let marks = rig.trace.events.map { $0.getIntegerValueField(.eventSourceUserData) }
        #expect(marks == Array(repeating: MiniScreenScrollPoster.userDataMark, count: 4))
        #expect(rig.trace.events.allSatisfy { $0.location == spot })
    }

    /// Input: a spot 150 map points down a 260 point map. Expected: both go out at (668, 1002).
    /// Why: locations share the window list's top-left space, so the map's bottom is the display's bottom.
    @Test("a map spot is posted in top-left global points, so the map's bottom is the screen's bottom")
    func mapSpotIsPostedInTopLeftGlobalPoints() throws {
        let projection = try #require(MiniScreenProjection(display: display, mapWidth: 260))
        let mapSpot = projection.screenPoint(fromMap: CGPoint(x: 100, y: 150))
        let rig = Rig()
        let started = try rig.session.begin(target: target, spot: mapSpot)
        #expect(started)
        let whole = CGPoint(x: 668, y: 1002)
        #expect(rig.trace.events.map(\.location) == [whole, whole])
    }
}
