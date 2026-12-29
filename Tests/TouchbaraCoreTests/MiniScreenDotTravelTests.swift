import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen dot travel")
struct MiniScreenDotTravelTests {
    @Test("a finger moving up starts the dot below the pointer and runs it up through the pointer")
    func fingerUpRunsUp() {
        // Input: the pointer at (100, 500), a finger movement of 10 points up, and a lead of 24.
        // Expected: the dot starts at (100, 524), below the pointer; after 24 points of travel up it is on
        // the pointer; after 48 it is at (100, 476), above the pointer.
        let travel = MiniScreenDotTravel(
            spot: CGPoint(x: 100, y: 500), fingerDelta: CGVector(dx: 0, dy: -10), lead: 24)
        #expect(travel?.start == CGPoint(x: 100, y: 524))
        #expect(travel?.centre(travelled: CGVector(dx: 0, dy: -24)) == CGPoint(x: 100, y: 500))
        #expect(travel?.centre(travelled: CGVector(dx: 0, dy: -48)) == CGPoint(x: 100, y: 476))
    }

    @Test("the dot stops at its two ends and never goes past the lead on either side")
    func dotStopsAtItsEnds() {
        // Input: the same path as above. Expected: 80 points of travel up stays at the far end (100, 476),
        // and 10 points of travel down stays at the start (100, 524).
        let travel = MiniScreenDotTravel(
            spot: CGPoint(x: 100, y: 500), fingerDelta: CGVector(dx: 0, dy: -10), lead: 24)
        #expect(travel?.centre(travelled: CGVector(dx: 0, dy: -80)) == CGPoint(x: 100, y: 476))
        #expect(travel?.centre(travelled: CGVector(dx: 0, dy: 10)) == CGPoint(x: 100, y: 524))
    }

    @Test("a finger moving sideways runs the dot sideways through the pointer, by the same rule")
    func sidewaysFollowsTheSameRule() {
        // Input: the pointer at (100, 100), a finger movement of 5 points to the right, and a lead of 24.
        // Expected: the dot starts at (76, 100), and 30 points of travel to the right puts it at (106, 100).
        let travel = MiniScreenDotTravel(
            spot: CGPoint(x: 100, y: 100), fingerDelta: CGVector(dx: 5, dy: 0), lead: 24)
        #expect(travel?.start == CGPoint(x: 76, y: 100))
        #expect(travel?.centre(travelled: CGVector(dx: 30, dy: 0)) == CGPoint(x: 106, y: 100))
    }

    @Test("no path comes from no movement, a movement or spot that is not finite, or a lead not above zero")
    func noPathWithoutAFiniteDirection() {
        // Input: a zero movement, a movement with a NaN part, a spot with a NaN part, a lead of 0 and a lead
        // of -3. Expected: no path in any of the five cases, so the dot is never placed from a direction
        // that does not exist.
        let spot = CGPoint(x: 100, y: 100)
        let right = CGVector(dx: 1, dy: 0)
        #expect(MiniScreenDotTravel(spot: spot, fingerDelta: .zero, lead: 24) == nil)
        #expect(
            MiniScreenDotTravel(spot: spot, fingerDelta: CGVector(dx: CGFloat.nan, dy: 1), lead: 24) == nil)
        #expect(MiniScreenDotTravel(spot: CGPoint(x: CGFloat.nan, y: 0), fingerDelta: right, lead: 24) == nil)
        #expect(MiniScreenDotTravel(spot: spot, fingerDelta: right, lead: 0) == nil)
        #expect(MiniScreenDotTravel(spot: spot, fingerDelta: right, lead: -3) == nil)
    }

    @Test("a travel that is not finite has no centre, so the dot is not moved to it")
    func nonFiniteTravelHasNoCentre() {
        // Input: a path, then travel of infinity and of NaN. Expected: no centre for either, since the dot
        // window traps a point that is not finite.
        let travel = MiniScreenDotTravel(
            spot: CGPoint(x: 100, y: 500), fingerDelta: CGVector(dx: 0, dy: -10), lead: 24)
        #expect(travel?.centre(travelled: CGVector(dx: CGFloat.infinity, dy: 0)) == nil)
        #expect(travel?.centre(travelled: CGVector(dx: CGFloat.nan, dy: 0)) == nil)
    }
}
