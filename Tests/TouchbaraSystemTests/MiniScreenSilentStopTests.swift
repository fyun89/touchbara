import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The silent stop, for a lock or a sleep. It posts at most the one end event that closes an open scroll or coast,
/// and starts no coast from a flick. Afterwards the session is idle: the ordinary end and stop calls post nothing,
/// and a later swipe begins as usual. Times come from the trace's clock, and the waits are run by hand. Nothing posts
/// or waits for real time.
@Suite("mini screen silent stop")
struct MiniScreenSilentStopTests {
    /// Moves the finger 40 points down at time 0 and 40 more at 0.02 seconds. A lift at 0.02
    /// seconds is then a flick of 2000 points a second, fast enough to coast.
    private func moveAsFlick(_ rig: Rig) throws {
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
    }

    /// A flicked swipe that has lifted and is coasting: its scroll's end and the coast's first
    /// momentum phase are out.
    private func coastingRig() throws -> Rig {
        let rig = try startedRig()
        try moveAsFlick(rig)
        try rig.session.end()
        return rig
    }

    /// Input: a flicked swipe whose scroll has begun, then a lock before the lift. Expected: the
    /// scroll's ended phase, and no momentum phase, although the flick is fast enough to coast.
    /// Why: a coast started at the lock would move the content after the lock.
    @Test("a lock during a flick ends the scroll with one end event and starts no coast")
    func lockDuringFlickEndsScrollOnce() throws {
        let rig = try startedRig()
        try moveAsFlick(rig)
        try rig.session.stopSilently()
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(
            rig.trace.entries == [
                "move", "scroll began 0", "scroll changed 40", "scroll changed 40", "scroll ended 0"
            ])
        #expect(!rig.session.isActive)
    }

    /// Input: a flick that is coasting, then a lock. Expected: one momentum end as the last entry, and nothing more
    /// once the coast's frame wait runs. Why: the coast's frames would carry on moving the content after the lock.
    @Test("a lock during a coast posts one momentum end, and no later frame posts")
    func lockDuringCoastEndsItOnce() throws {
        let rig = try coastingRig()
        #expect(rig.trace.entries.last == "momentum begin 32")
        try rig.session.stopSilently()
        #expect(rig.trace.entries.suffix(1) == ["momentum end 0"])
        let countAtLock = rig.trace.entries.count
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries.count == countAtLock)
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begins, 40 points of scroll go out, then a lock, and the scheduled work runs afterwards.
    /// Expected: the scroll's one ended phase is the last event, and nothing more is posted after the lock. Why:
    /// the events before the lock have gone out already, so the lock only closes the scroll they opened.
    @Test("a lock during a swipe posts its one ended phase, and nothing after it")
    func lockDuringSwipePostsOneEndedPhase() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.stopSilently()
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries == ["move", "scroll began 0", "scroll changed 40", "scroll ended 0"])
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begins, a flick's two moves go out, and the lift comes straight after, then a lock. Expected: the
    /// lift's coast is stopped at once, with one momentum end, and no frame posts after the lock. Why: a lock that
    /// follows a lift must close the coast the lift started, and no later frame may move the content on a locked
    /// screen.
    @Test("a lock straight after a flick's lift posts one momentum end, and no frame after it")
    func lockAfterFlickLiftPostsOneMomentumEnd() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        try moveAsFlick(rig)
        try rig.session.end()
        #expect(rig.trace.entries.last == "momentum begin 32")
        try rig.session.stopSilently()
        #expect(rig.trace.entries.suffix(1) == ["momentum end 0"])
        let countAtLock = rig.trace.entries.count
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries.count == countAtLock)
        #expect(!rig.session.isActive)
    }

    /// Input: a swipe begun and settled, a silent stop, then a new begin. Expected: the new begin is
    /// accepted and the session is active again. Why: the mini screen starts again on unlock with the same
    /// session, so the session must not keep the old swipe open.
    @Test("a swipe can begin after a silent stop, as it does after a start")
    func swipeBeginsAfterLockStop() throws {
        let rig = try startedRig()
        try rig.session.stopSilently()
        let began = try rig.session.begin(target: target, spot: spot)
        #expect(began)
        #expect(rig.session.isActive)
    }

    /// Input: an idle session, then a lock. Expected: no event is posted, and the session stays idle.
    /// Why: a lock while the mini screen has no swipe or coast open must not post anything.
    @Test("a lock with nothing open posts no event")
    func lockWithNothingOpenPostsNothing() throws {
        let rig = Rig()
        try rig.session.stopSilently()
        #expect(rig.trace.events.isEmpty)
        #expect(!rig.session.isActive)
    }

    /// Input: a silent stop of an open scroll, then the ordinary end and a scroll. Expected: no event
    /// after the lock's one end event. Why: the touch cancel that follows a lock calls the ordinary end,
    /// which must find the swipe closed.
    @Test("after a silent stop, the ordinary end and a late scroll post nothing")
    func ordinaryEndAfterLockPostsNothing() throws {
        let rig = try startedRig()
        try rig.session.stopSilently()
        let countAtLock = rig.trace.events.count
        try rig.session.end()
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.events.count == countAtLock)
    }

    /// Input: a swipe run through the router, its two flick moves, then the silent stop of the session, then the calls
    /// the ordinary stop makes: the coast stop, the swipe cancel and a touch end. Expected: the began phase and the
    /// changes go out as they arrive, and after the lock only the scroll's ended phase, with no momentum phase. Why:
    /// the app stops the session first, so the ordinary stop that follows must find nothing open and start no coast.
    @Test("the ordinary stop calls after a silent stop post nothing, through the router")
    func routerStopAfterLockPostsNothing() throws {
        let rig = Rig()
        let windows = MiniScreenWindowList()
        windows.update([MiniScreenFixtures.read(number: 42, pid: 99)])
        let router = MiniScreenGestureRouter(
            raiser: FakeRaiser(), session: rig.session, dot: FakeDot(), windows: windows, isTrusted: { true },
            dotLead: 24, report: { _ in })
        router.route(.beginSwipe(target: target, spot: spot))
        rig.trace.time = 0
        router.route(.scroll(delta: CGVector(dx: 0, dy: 40)))
        rig.trace.time = 0.02
        router.route(.scroll(delta: CGVector(dx: 0, dy: 40)))
        try rig.session.stopSilently()
        router.stopCoast()
        router.cancelSwipe()
        router.route(.endSwipe)
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(
            rig.trace.entries == [
                "move", "scroll began 0", "scroll changed 40", "scroll changed 40", "scroll ended 0"
            ])
    }
}
