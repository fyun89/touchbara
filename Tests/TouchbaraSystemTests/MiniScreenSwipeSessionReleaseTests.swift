import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// A session that is released while it holds a swipe. Nothing it left at the window server may outlive it: a scroll
/// phase that has begun is ended. Driven by the fakes of the swipe session world.
@Suite("mini screen swipe session release")
struct MiniScreenSwipeSessionReleaseTests {
    /// Input: a swipe begins, so its move and began phase go out at once, then the session is released, and the
    /// scheduled work runs afterwards. Expected: the scroll is ended at the spot once, and the late work posts nothing
    /// more. Why: a released session must not leave a scroll open, and no late work may post into it.
    @Test("a session released right after begin ends its scroll once, and late work posts nothing more")
    func releasedRightAfterBeginEndsTheScrollOnce() throws {
        let trace = Trace(listed: [42])
        var session: MiniScreenSwipeSession? = MiniScreenSwipeSession(
            sink: trace, windows: trace, scheduler: trace, clock: trace)
        _ = try session?.begin(target: target, spot: spot)
        weak let released = session
        session = nil
        #expect(released == nil)
        trace.runWaitsUntilNoneIsLeft()
        #expect(trace.entries == wholeSwipe())
    }

    /// Input: a swipe has begun, so its began phase has gone out, then the session is released. Expected: the scroll
    /// is ended at the spot. Why: a scroll phase left open at the window server never closes on its own.
    @Test("a session released after its began phase ends the open scroll")
    func releasedAfterBeganEndsTheScroll() throws {
        let trace = Trace(listed: [42])
        var session: MiniScreenSwipeSession? = MiniScreenSwipeSession(
            sink: trace, windows: trace, scheduler: trace, clock: trace)
        _ = try session?.begin(target: target, spot: spot)
        weak let released = session
        session = nil
        #expect(released == nil)
        #expect(trace.entries == wholeSwipe())
        #expect(trace.events.last?.location == spot)
    }

    /// Input: a swipe begins and lifts slowly, so its end goes out at once, then the session is released. Expected:
    /// the whole swipe has gone out in order, and the release posts nothing more. Why: a lift that ended the scroll
    /// leaves nothing open, so the release has nothing left to close.
    @Test("a session released after a slow lift posts the whole swipe and nothing more")
    func releasedAfterASlowLiftPostsNothingMore() throws {
        let trace = Trace(listed: [42])
        var session: MiniScreenSwipeSession? = MiniScreenSwipeSession(
            sink: trace, windows: trace, scheduler: trace, clock: trace)
        _ = try session?.begin(target: target, spot: spot)
        try session?.end()
        weak let released = session
        session = nil
        #expect(released == nil)
        trace.runWaitsUntilNoneIsLeft()
        #expect(trace.entries == wholeSwipe())
    }
}
