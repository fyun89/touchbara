import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The coast after a flick, as pure arithmetic: each tick's movement follows an exponential decay of the speed, and the
/// coast stops once the speed is below the stop speed. Movements are screen points in the direction the finger moved.
@Suite("mini screen coast")
struct MiniScreenCoastTests {
    /// Input: a coast from 1000 points a second to the right. Expected: the first tick moves 16.392 points right,
    /// which is 1000 times the 0.5 second decay time times (1 minus e to the minus one thirtieth), the distance one
    /// 60 Hz frame covers. Why: the first frame after a lift must move by the decay of one frame, neither a jump
    /// nor a stall.
    @Test("the first tick covers the distance one frame of decay covers")
    func firstTickCoversOneFrameOfDecay() throws {
        var coast = MiniScreenCoast(velocity: CGVector(dx: 1000, dy: 0))
        let first = coast.nextMovement()
        let step = try #require(first)
        #expect(abs(step.dx - 16.392) < 0.001)
        #expect(step.dy == 0)
    }

    /// Input: a coast from 1000 points a second to the right, after one tick. Expected: the speed is 967.216 points a
    /// second, which is the speed times e to the minus one thirtieth. Why: the speed must fall by the same factor each
    /// frame, or the coast would not slow down the way a finger's momentum does.
    @Test("the speed falls by the same factor each frame")
    func speedFallsByTheFrameDecay() throws {
        var coast = MiniScreenCoast(velocity: CGVector(dx: 1000, dy: 0))
        let first = coast.nextMovement()
        _ = try #require(first)
        #expect(abs(coast.velocity.dx - 967.216) < 0.001)
    }

    /// Input: a coast from 2000 points a second straight down, run until it stops. Expected: 126 steps, whose sum is
    /// 1000 times (1 minus e to the minus 126 over 30), which is 985.00 points. Why: a coast covers the distance its
    /// speed promises, less the part left once the speed is below 30 points a second, and then it stops.
    @Test("a coast covers the speed times the decay time, and then stops below the stop speed")
    func coastCoversTheDistanceThenStops() throws {
        var coast = MiniScreenCoast(velocity: CGVector(dx: 0, dy: 2000))
        var total: CGFloat = 0
        var steps = 0
        while let step = coast.nextMovement() {
            total += step.dy
            steps += 1
            try #require(steps <= 10_000)
        }
        #expect(steps == 126)
        #expect(abs(total - 985.004) < 0.01)
        let after = coast.nextMovement()
        #expect(after == nil)
    }

    /// Input: a coast whose speed is already below the stop speed of 30 points a second. Expected: no movement at all,
    /// now or on the next call. Why: a slow lift must not coast, and a coast that has stopped must stay stopped.
    @Test("a coast below the stop speed takes no step, now or later")
    func slowCoastTakesNoStep() {
        var coast = MiniScreenCoast(velocity: CGVector(dx: 10, dy: 0))
        let first = coast.nextMovement()
        let second = coast.nextMovement()
        #expect(first == nil)
        #expect(second == nil)
    }

    /// Input: a coast from 300 points a second right and 400 points a second up, so the velocity is (300, -400).
    /// Expected: the first tick moves in the same direction on both axes, so the two movements are in the ratio
    /// 300 to minus 400. Why: a diagonal flick must keep its direction as it slows down.
    @Test("the movement keeps the direction of the velocity on both axes")
    func movementKeepsTheDirection() throws {
        var coast = MiniScreenCoast(velocity: CGVector(dx: 300, dy: -400))
        let first = coast.nextMovement()
        let step = try #require(first)
        #expect(abs(step.dx / step.dy - (-0.75)) < 1e-9)
    }
}
