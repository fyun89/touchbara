import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The coast after a flick. A fast lift posts momentum phases that decay and stop. A stop, a new swipe, a window that
/// leaves or a release ends the coast at once. Times come from the trace's clock, which each test sets, and the waits
/// are run by hand. Nothing posts, raises or waits for real time.
@Suite("mini screen swipe session coast")
struct MiniScreenSwipeSessionCoastTests {
    /// A swipe that is 2000 points a second down when it lifts: 40 points down at time 0 and 40 more at 0.02 seconds,
    /// then the lift at 0.02 seconds. Its began phase has gone out.
    private func flickedDownRig() throws -> Rig {
        let rig = try startedRig()
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        return rig
    }

    /// The momentum events the trace posted, in order.
    private func momentumEvents(_ trace: Trace) -> [CGEvent] {
        trace.events.filter { $0.getIntegerValueField(.scrollWheelEventMomentumPhase) != 0 }
    }

    /// Scrolls the open swipe on `rig` 40 points down at `start` seconds and 40 more at 0.02 seconds after that, then
    /// lifts it. The trace's clock is set to each time, so the lift is measured at 2000 points a second.
    private func flick(_ rig: Rig, from start: TimeInterval) throws {
        rig.trace.time = start
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = start + 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
    }

    /// Input: a flicked swipe lifts. Expected: the scroll's ended phase goes out first, then a momentum begin of 32
    /// pixels, the same sign as the swipe's changes, so the coast carries on in the direction of the finger. Why: the
    /// coast must follow the scroll's end.
    @Test("a fast lift posts the momentum begin after the scroll's end")
    func fastLiftPostsTheMomentumBeginAfterTheEnd() throws {
        let rig = try flickedDownRig()
        #expect(
            rig.trace.entries == [
                "move", "scroll began 0", "scroll changed 40", "scroll changed 40",
                "scroll ended 0", "momentum begin 32"
            ])
        #expect(rig.session.isActive)
    }

    /// Input: a flicked swipe's coast runs to its end. Expected: the momentum changes decay from about 32 pixels to
    /// none, the phases run begin, continue, then end, and the total is about 985 pixels. That is the flick's 1000
    /// points (2000 points a second for 0.5 seconds) less the part left below 30 points a second. Why: a coast covers
    /// the distance its speed promises, then stops, and the system must see it end.
    @Test("the momentum decays, covers about the flick's distance, and ends with a momentum end")
    func momentumDecaysAndEnds() throws {
        let rig = try flickedDownRig()
        rig.trace.runWaitsUntilNoneIsLeft()
        let momentum = momentumEvents(rig.trace)
        let phases = momentum.map { $0.getIntegerValueField(.scrollWheelEventMomentumPhase) }
        #expect(phases.first == 1)
        #expect(phases.last == 3)
        #expect(phases.dropFirst().dropLast().allSatisfy { $0 == 2 })
        let pixels = momentum.map { $0.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) }
        #expect(abs(pixels.reduce(0, +) - 985) <= 1)
        #expect(abs(pixels[0]) >= 30)
        #expect(abs(pixels[pixels.count - 2]) <= 1)
        #expect(pixels.last == 0)
        #expect(!rig.session.isActive)
    }

    /// Input: a flicked swipe's coast runs to its end. Expected: every entry from the coast's begin to the last
    /// one is a momentum phase, and the last entry is the momentum end. Why: the coast posts nothing but its own
    /// phases until it ends, so the system sees one continuous coast.
    @Test("the coast posts only momentum phases, from its begin to its momentum end")
    func coastPostsOnlyMomentumPhases() throws {
        let rig = try flickedDownRig()
        rig.trace.runWaitsUntilNoneIsLeft()
        let entries = rig.trace.entries
        #expect(entries.dropFirst(5).allSatisfy { $0.hasPrefix("momentum") })
        #expect(entries.last == "momentum end 0")
    }

    /// Input: a flicked swipe's coast has posted one continue, then a stop. Expected: a momentum end goes out at once,
    /// the session is no longer active, and the coast's next tick posts nothing. Why: a new touch stops the coast at
    /// once, and a tick left over from it must not post into anything that comes later.
    @Test("a stop ends the coast at once: a momentum end, and later ticks post nothing")
    func stopEndsTheCoastAtOnce() throws {
        let rig = try flickedDownRig()
        rig.trace.runNextWait()
        try rig.session.stopCoast()
        #expect(rig.trace.entries.suffix(1) == ["momentum end 0"])
        #expect(!rig.session.isActive)
        let settled = rig.trace.entries
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries == settled)
    }

    /// Input: a flicked swipe's coast is under way, and a new swipe begins. Expected: the momentum end goes out first,
    /// then the new swipe's move and began phase, all at once, and the coast's pending frame posts nothing once the
    /// waits run. Why: the new touch ends the coast at once, and the new swipe starts at once after it, with no wait
    /// between. A frame left over from the replaced coast must not post into the new swipe.
    @Test("a new swipe ends the coast at once, and its move and began phase follow at once")
    func newSwipeEndsTheCoastAtOnce() throws {
        let rig = try flickedDownRig()
        rig.trace.runNextWait()
        let started = try rig.session.begin(target: target, spot: spot)
        #expect(started)
        #expect(rig.trace.entries.suffix(3) == ["momentum end 0", "move", "scroll began 0"])
        #expect(rig.session.isActive)
        let settled = rig.trace.entries
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries == settled)
    }

    /// Input: a flicked swipe's coast A has a frame pending. A second swipe begins, which ends coast A, and it flicks
    /// again from 1 second on the clock, so coast B starts with its own frame pending. Expected: running the oldest
    /// pending frame, which is A's leftover, posts nothing. Why: a frame left over from a replaced coast must not
    /// drive the new coast, or the new coast would run at double rate.
    @Test("two quick flicks: a leftover frame of the first coast posts nothing")
    func twoQuickFlicksLeaveNoFrameOfTheFirstCoast() throws {
        let rig = try flickedDownRig()
        let started = try rig.session.begin(target: target, spot: spot)
        #expect(started)
        try flick(rig, from: 1)
        #expect(rig.trace.entries.last == "momentum begin 32")
        let beforeLeftover = rig.trace.entries
        rig.trace.runNextWait()
        #expect(rig.trace.entries == beforeLeftover)
    }

    /// Input: a fast lift, its coast started at once, then a stop straight after. Expected: the stop reports that it
    /// stopped a coast, the coast's momentum end goes out at once, and no later frame posts. Why: a stop that follows a
    /// flick's lift ends the coast the lift started, as it ends any other coast.
    @Test("a stop straight after a fast lift ends the coast the lift started, and nothing follows")
    func stopStraightAfterAFlickEndsItsCoast() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        #expect(rig.trace.entries.last == "momentum begin 32")
        #expect(try rig.session.stopCoast())
        #expect(rig.trace.entries.last == "momentum end 0")
        #expect(!rig.session.isActive)
        let settled = rig.trace.entries
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries == settled)
    }

    /// Input: a flicked swipe's coast is under way, and its window leaves the list, which the window check finds.
    /// Expected: a momentum end goes out at once. Why: a coast must not keep scrolling a window that is gone.
    @Test("a window leaving stops the coast at once, when the window check finds it")
    func windowLeavingStopsTheCoastAtOnce() throws {
        let rig = try flickedDownRig()
        rig.trace.listed = []
        try rig.session.endIfTargetGone()
        #expect(rig.trace.entries.suffix(1) == ["momentum end 0"])
        #expect(!rig.session.isActive)
    }

    /// Input: the same coast, but the window leaves and no check runs, so the next tick finds it gone. Expected: the
    /// same momentum end. Why: a coast that runs into a gone window still stops at its next tick.
    @Test("a window leaving stops the coast at its next tick when no check runs")
    func windowLeavingStopsTheCoastAtTheNextTick() throws {
        let rig = try flickedDownRig()
        rig.trace.listed = []
        rig.trace.runNextWait()
        #expect(rig.trace.entries.suffix(1) == ["momentum end 0"])
        #expect(!rig.session.isActive)
    }

    /// Input: a flicked swipe whose window leaves the list while the finger keeps moving. The next move finds the
    /// window gone. That move is at 0.02 seconds, where a lift would run at 2000 points a second. Expected: the move
    /// ends the swipe with its scroll end, and no momentum phase goes out. Why: a flick must not coast into a window
    /// that is no longer listed.
    @Test("a fast swipe whose window has left ends without a coast, when the next move finds it gone")
    func goneWindowAtTheNextMoveDoesNotCoast() throws {
        let rig = try startedRig()
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.listed = []
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40", "scroll changed 40"))
        #expect(!rig.session.isActive)
    }

    /// Input: a lift at 50 points a second, which is 1 point down at time 0 and 1 more at 0.02 seconds. Expected: the
    /// swipe ends as it does without a flick, with its end, and no coast. Why: a slow lift is only the end of a scroll.
    @Test("a lift under the flick speed does not coast")
    func slowLiftDoesNotCoast() throws {
        let rig = try startedRig()
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 1))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 1))
        try rig.session.end()
        #expect(rig.trace.entries == wholeSwipe("scroll changed 1", "scroll changed 1"))
        #expect(!rig.session.isActive)
    }

    /// Input: a fast movement, then the finger rests until 0.52 seconds, and the lift comes then. Expected: no coast.
    /// Why: the speed is the movement over the last tenth of a second before the lift, so a finger at rest has none.
    @Test("a lift after the finger rested before it does not coast")
    func restingBeforeTheLiftDoesNotCoast() throws {
        let rig = try startedRig()
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.52
        try rig.session.end()
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40", "scroll changed 40"))
        #expect(!rig.session.isActive)
    }

    /// Input: a fast movement measured by a clock that does not move, so both scrolls and the lift are at time 0.
    /// Expected: no coast. Why: a lift with no time between its moves has no measurable speed, and must not coast at
    /// an infinite speed.
    @Test("a clock that does not move never makes a lift a flick")
    func frozenClockNeverCoasts() throws {
        let rig = try startedRig()
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        #expect(rig.trace.entries == wholeSwipe("scroll changed 40", "scroll changed 40"))
        #expect(!rig.session.isActive)
    }

    /// Input: three moves of 20 points down at 0, 0.0005 and 0.001 seconds, then the lift at 0.0011 seconds. All of it
    /// lands within one frame, as a stalled main thread delivers it. Expected: the three changes go out, then the swipe
    /// ends with its scroll end, and no momentum phase goes out. Why: a burst of moves carries no speed, so a short
    /// swipe must not coast into tens of thousands of points.
    @Test("a burst of moves within one frame, then a lift, never makes a flick")
    func burstWithinOneFrameDoesNotCoast() throws {
        let rig = try startedRig()
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 20))
        rig.trace.time = 0.0005
        try rig.session.scroll(by: CGVector(dx: 0, dy: 20))
        rig.trace.time = 0.001
        try rig.session.scroll(by: CGVector(dx: 0, dy: 20))
        rig.trace.time = 0.0011
        try rig.session.end()
        #expect(
            rig.trace.entries == wholeSwipe("scroll changed 20", "scroll changed 20", "scroll changed 20"))
        #expect(!rig.session.isActive)
    }

    /// Input: a sideways flick, 40 points right at time 0 and 40 more at 0.02 seconds, then the lift. Expected: the
    /// momentum begin moves 32 pixels on the horizontal axis only, with the same sign as the swipe's changes. Why: a
    /// flick coasts on both axes with the same sign convention.
    @Test("a sideways flick coasts on the horizontal axis only, with the same sign as its changes")
    func sidewaysFlickCoastsHorizontally() throws {
        let rig = try startedRig()
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 40, dy: 0))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 40, dy: 0))
        try rig.session.end()
        let begin = try #require(momentumEvents(rig.trace).first)
        #expect(begin.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 0)
        #expect(begin.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 32)
    }

    /// Input: a flicked swipe's coast runs to its end. Expected: every momentum event is at the spot, carries the mark
    /// and has no scroll phase, and the phases run begin, continue, then end. Why: the system reads a coast from its
    /// momentum phases, and the mini screen's own events must stay marked and at the spot.
    @Test("every momentum event is marked, at the spot, with no scroll phase")
    func momentumEventsAreMarkedAndAtTheSpot() throws {
        let rig = try flickedDownRig()
        rig.trace.runWaitsUntilNoneIsLeft()
        let momentum = momentumEvents(rig.trace)
        #expect(momentum.allSatisfy { $0.getIntegerValueField(.scrollWheelEventScrollPhase) == 0 })
        #expect(
            momentum.allSatisfy {
                $0.getIntegerValueField(.eventSourceUserData) == MiniScreenScrollPoster.userDataMark
            })
        #expect(momentum.allSatisfy { $0.location == spot })
    }

    /// Input: a flicked swipe's coast is under way, and the session is released. Expected: a momentum end goes out at
    /// the spot, and the session is gone. Why: a released session must not leave the coast open at the window server.
    @Test("a session released during its coast ends the momentum")
    func releasedDuringTheCoastEndsTheMomentum() throws {
        var rig: Rig? = try flickedDownRig()
        let trace = try #require(rig?.trace)
        weak let released = rig?.session
        rig = nil
        #expect(released == nil)
        #expect(trace.entries.suffix(1) == ["momentum end 0"])
        #expect(trace.events.last?.location == spot)
    }

    /// Input: a fast movement, 40 points down at time 0 and 40 more at 0.02 seconds, then the lift, with no wait
    /// between them. Expected: the began, changes and end go out at once, the coast's momentum begin of 32 follows
    /// them, and the coast runs to its end with one momentum end. Why: a flick that lifts right after its began phase
    /// coasts at once.
    @Test("a flick that lifts right after its began phase coasts at once")
    func flickLiftingRightAfterBeganCoastsAtOnce() throws {
        let rig = Rig()
        try rig.session.begin(target: target, spot: spot)
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        #expect(
            rig.trace.entries == [
                "move", "scroll began 0", "scroll changed 40", "scroll changed 40",
                "scroll ended 0", "momentum begin 32"
            ])
        #expect(rig.session.isActive)
        rig.trace.runWaitsUntilNoneIsLeft()
        let entries = rig.trace.entries
        #expect(entries.filter { $0 == "momentum end 0" }.count == 1)
        #expect(entries.last == "momentum end 0")
        #expect(!rig.session.isActive)
    }

    /// Input: a flicked swipe's coast is under way, and a new swipe is offered on another window that is not listed.
    /// Expected: the new swipe is refused, nothing more is posted at that moment, and the coast goes on with its next
    /// frame. Why: a refused swipe must not stop a coast, or the panel would lose its scroll for no reason the user
    /// chose.
    @Test("a new swipe that is refused leaves the coast running")
    func refusedSwipeLeavesTheCoastRunning() throws {
        let rig = try flickedDownRig()
        rig.trace.runNextWait()
        let unlisted = MiniScreenTarget(windowNumber: 43, ownerPID: 99)
        let before = rig.trace.entries
        let started = try rig.session.begin(target: unlisted, spot: spot)
        #expect(!started)
        #expect(rig.trace.entries == before)
        #expect(rig.session.isActive)
        rig.trace.runNextWait()
        #expect(rig.trace.entries.last?.hasPrefix("momentum continue") == true)
    }

    /// Input: two readings of the system clock, one after the other. Expected: the second is not earlier than the
    /// first, and the first is after the system started. Why: a flick's speed is measured between readings, so the
    /// clock must never go back, and it reads the uptime rather than a date.
    @Test("the system clock never reads an earlier time after a later one")
    func systemClockMovesForward() {
        let clock = SystemUptimeClock()
        let first = clock.now()
        let second = clock.now()
        #expect(second >= first)
        #expect(first > 0)
    }
}
