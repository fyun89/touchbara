import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// A pointer the test sets. The coast reads it at each of its frames, so a test moves the pointer or presses a button
/// between the frames it runs by hand. No real pointer is read.
private final class FakePointer: PointerReading {
    var location: CGPoint
    var isButtonDown: Bool

    init(location: CGPoint, isButtonDown: Bool = false) {
        self.location = location
        self.isButtonDown = isButtonDown
    }
}

/// A session with `pointer` as its pointer reader. Its sink, window list, scheduler and clock are one trace, as in the
/// other swipe tests, and the window of `target` is listed.
private struct PointerRig {
    let trace: Trace
    let pointer: FakePointer
    let session: MiniScreenSwipeSession

    init(pointer: FakePointer) {
        let trace = Trace(listed: [42])
        self.trace = trace
        self.pointer = pointer
        session = MiniScreenSwipeSession(
            sink: trace, windows: trace, scheduler: trace, clock: trace, pointer: pointer)
    }
}

/// The coast stopped by the pointer. A coast's frame reads the pointer. The coast stops, with one momentum end at the
/// spot, when the mouse is in use: a button is held down, or the pointer has moved 1 point or more from the spot. A
/// movement under 1 point does not stop it, and a live swipe never reads the pointer. Times come from the trace's
/// clock, and the frames are run by hand. Nothing is posted to the window server, and no real pointer is read.
@Suite("mini screen coast stop by the pointer")
struct MiniScreenCoastPointerTests {
    /// A swipe that begins on the spot, then runs 40 points down at time 0 and 40 more at 0.02 seconds, and lifts. The
    /// lift is a flick, so a coast is under way with its first frame pending. The pointer is `pointer`.
    private func flickedDownCoast(pointer: FakePointer = FakePointer(location: spot)) throws -> PointerRig {
        let rig = PointerRig(pointer: pointer)
        let started = try rig.session.begin(target: target, spot: spot)
        try #require(started)
        rig.trace.time = 0
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        rig.trace.time = 0.02
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        try rig.session.end()
        return rig
    }

    /// Input: a flicked coast whose pointer stays on the spot. Expected: its next frame posts a momentum continue,
    /// and the coast is still active. Why: the coast holds the pointer at its spot, so a pointer still there means
    /// the mouse is not in use, and the flick carries on.
    @Test("a pointer on the spot lets the coast's next frame continue")
    func pointerOnTheSpotLetsTheCoastContinue() throws {
        let rig = try flickedDownCoast()
        rig.trace.runNextWait()
        #expect(rig.trace.entries.last?.hasPrefix("momentum continue") == true)
        #expect(rig.session.isActive)
    }

    /// Input: a flicked coast whose pointer is 0.6 points right and 0.6 points down of the spot, about 0.85 points
    /// away, before the next frame. Expected: the frame posts a momentum continue, and the coast is still active. Why:
    /// a movement under 1 point is not taken for the mouse being used.
    @Test("a pointer less than 1 point from the spot lets the coast continue")
    func pointerUnderOnePointLetsTheCoastContinue() throws {
        let rig = try flickedDownCoast()
        rig.pointer.location = CGPoint(x: spot.x + 0.6, y: spot.y + 0.6)
        rig.trace.runNextWait()
        #expect(rig.trace.entries.last?.hasPrefix("momentum continue") == true)
        #expect(rig.session.isActive)
    }

    /// Input: a flicked coast, and the pointer moves 5 points right of the spot before the next frame. Expected: that
    /// frame posts one momentum end, at the spot, and nothing else. The coast is no longer active, and the frames that
    /// are left post nothing. Why: the mouse is in use, so the coast ends at once, and the window it scrolls is closed
    /// by its momentum end.
    @Test(
        "a pointer 5 points from the spot stops the coast at its next frame, with one momentum end at the spot"
    )
    func pointerFivePointsAwayStopsTheCoast() throws {
        let rig = try flickedDownCoast()
        let beforeFrame = rig.trace.entries
        rig.pointer.location = CGPoint(x: spot.x + 5, y: spot.y)
        rig.trace.runNextWait()
        #expect(rig.trace.entries == beforeFrame + ["momentum end 0"])
        #expect(rig.trace.events.last?.location == spot)
        #expect(!rig.session.isActive)
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries == beforeFrame + ["momentum end 0"])
    }

    /// Input: a flicked coast, and the pointer moves exactly 1 point right of the spot before the next frame.
    /// Expected: that frame posts the one momentum end at the spot, and no continue. Why: the limit is 1 point or
    /// more, so a movement of exactly 1 point stops the coast.
    @Test("a pointer exactly 1 point from the spot stops the coast")
    func pointerExactlyOnePointAwayStopsTheCoast() throws {
        let rig = try flickedDownCoast()
        let beforeFrame = rig.trace.entries
        rig.pointer.location = CGPoint(x: spot.x + 1, y: spot.y)
        rig.trace.runNextWait()
        #expect(rig.trace.entries == beforeFrame + ["momentum end 0"])
        #expect(!rig.session.isActive)
    }

    /// Input: a flicked coast, and the pointer moves 0.8 points right and 0.8 points down before the next frame.
    /// That is about 1.13 points from the spot, while neither axis moved 1 point. Expected: the frame stops the coast,
    /// with one momentum end at the spot. Why: the distance is measured across both axes, so a diagonal movement
    /// counts once it reaches 1 point.
    @Test("a diagonal move of about 1.13 points stops the coast, though neither axis moved 1 point")
    func diagonalMoveStopsTheCoastByDistance() throws {
        let rig = try flickedDownCoast()
        let beforeFrame = rig.trace.entries
        rig.pointer.location = CGPoint(x: spot.x + 0.8, y: spot.y + 0.8)
        rig.trace.runNextWait()
        #expect(rig.trace.entries == beforeFrame + ["momentum end 0"])
        #expect(!rig.session.isActive)
    }

    /// Input: a flicked coast, and a mouse button is held down while the pointer is still on the spot before the next
    /// frame. Expected: that frame stops the coast, with one momentum end at the spot, and posts no continue. Why: a
    /// button held down is the mouse in use, whether or not the pointer has moved.
    @Test("a mouse button held down stops the coast, with the pointer still on the spot")
    func buttonDownStopsTheCoast() throws {
        let rig = try flickedDownCoast()
        let beforeFrame = rig.trace.entries
        rig.pointer.isButtonDown = true
        rig.trace.runNextWait()
        #expect(rig.trace.entries == beforeFrame + ["momentum end 0"])
        #expect(!rig.session.isActive)
    }

    /// Input: a flicked coast, and the pointer cannot be read before the next frame, so its location is not a number.
    /// Expected: that frame stops the coast, with one momentum end at the spot. Why: a pointer that cannot be checked
    /// must not let the coast post on as if the mouse were idle, so an unreadable pointer counts as moved.
    @Test("a pointer that cannot be read stops the coast, as a moved pointer does")
    func unreadablePointerStopsTheCoast() throws {
        let rig = try flickedDownCoast()
        let beforeFrame = rig.trace.entries
        rig.pointer.location = CGPoint(x: CGFloat.nan, y: CGFloat.nan)
        rig.trace.runNextWait()
        #expect(rig.trace.entries == beforeFrame + ["momentum end 0"])
        #expect(!rig.session.isActive)
    }

    /// Input: a flicked coast that the pointer has stopped, then the pointer returns to the spot, and a stop is asked
    /// for. Expected: the stop finds no coast under way and posts nothing, and the frames that run later post nothing.
    /// Why: a coast that is already stopped must not post again, even when the pointer is back on its spot.
    @Test("a stop after the pointer has stopped the coast posts nothing more")
    func stopAfterThePointerStopPostsNothingMore() throws {
        let rig = try flickedDownCoast()
        rig.pointer.location = CGPoint(x: spot.x + 5, y: spot.y)
        rig.trace.runNextWait()
        let stopped = rig.trace.entries
        rig.pointer.location = spot
        let stoppedAgain = try rig.session.stopCoast()
        #expect(!stoppedAgain)
        rig.trace.runWaitsUntilNoneIsLeft()
        #expect(rig.trace.entries == stopped)
    }

    /// Input: a live swipe begins on the spot, then the pointer is 50 points right of the spot with a button held
    /// down, and the swipe scrolls 40 points down. Expected: the change goes out, and the swipe is still active. Why:
    /// the pointer decides only whether a coast goes on, so a swipe under way is never stopped by the mouse.
    @Test("a live swipe is not stopped by the pointer: its change still posts")
    func liveSwipeIgnoresThePointer() throws {
        let rig = PointerRig(pointer: FakePointer(location: spot))
        let started = try rig.session.begin(target: target, spot: spot)
        try #require(started)
        rig.pointer.location = CGPoint(x: spot.x + 50, y: spot.y)
        rig.pointer.isButtonDown = true
        try rig.session.scroll(by: CGVector(dx: 0, dy: 40))
        #expect(rig.trace.entries == ["move", "scroll began 0", "scroll changed 40"])
        #expect(rig.session.isActive)
    }
}
