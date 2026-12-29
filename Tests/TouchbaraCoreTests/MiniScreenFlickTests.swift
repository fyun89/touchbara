import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The speed of a lift, measured over the last tenth of a second before it, and the speed a lift must reach to coast.
/// Pure: the caller passes the finger's positions with the times they arrived, in time order, and the lift's time.
@Suite("mini screen flick")
struct MiniScreenFlickTests {
    /// Input: the finger at (0, 0) at 0.50 seconds, at (30, 0) at 0.95 seconds and at (50, 0) at 1.00 seconds, and
    /// the lift at 1.00 seconds. Expected: 400 points a second to the right, the 20 points of the last 0.05 seconds,
    /// because the 0.50 sample is older than the last tenth of a second and does not count. Why: the speed of a lift
    /// is measured over the last tenth of a second before it.
    @Test("the speed is the movement over the last tenth of a second before the lift")
    func speedIsTheMovementOverTheLastTenthOfASecond() {
        let samples = [
            MiniScreenFlickSample(position: .zero, time: 0.50),
            MiniScreenFlickSample(position: CGPoint(x: 30, y: 0), time: 0.95),
            MiniScreenFlickSample(position: CGPoint(x: 50, y: 0), time: 1.00)
        ]
        let velocity = MiniScreenFlick.velocity(of: samples, endingAt: 1.00)
        #expect(abs(velocity.dx - 400) < 1e-6)
        #expect(velocity.dy == 0)
    }

    /// Input: the samples (30, 0) at 0.95 seconds and (50, 0) at 1.00 seconds, and a third sample (500, 0) at 1.05
    /// seconds, after the lift at 1.00 seconds. Expected: the third is not counted, so the speed is still 400 points
    /// a second. Why: a lift is measured only up to the lift itself.
    @Test("samples after the lift are not counted")
    func samplesAfterTheLiftAreNotCounted() {
        let samples = [
            MiniScreenFlickSample(position: CGPoint(x: 30, y: 0), time: 0.95),
            MiniScreenFlickSample(position: CGPoint(x: 50, y: 0), time: 1.00),
            MiniScreenFlickSample(position: CGPoint(x: 500, y: 0), time: 1.05)
        ]
        let velocity = MiniScreenFlick.velocity(of: samples, endingAt: 1.00)
        #expect(abs(velocity.dx - 400) < 1e-6)
    }

    /// Input: the finger moved from 0.50 to 0.60 seconds, then rested until the lift at 1.00 seconds.
    /// Expected: no speed. Why: a finger that stopped before it lifted has no fling.
    @Test("a finger that rested before the lift has no speed")
    func restingBeforeTheLiftHasNoSpeed() {
        let samples = [
            MiniScreenFlickSample(position: .zero, time: 0.50),
            MiniScreenFlickSample(position: CGPoint(x: 50, y: 0), time: 0.60)
        ]
        #expect(MiniScreenFlick.velocity(of: samples, endingAt: 1.00) == .zero)
    }

    /// Input: a window with one sample, a window whose two samples share a time, as a clock that does not move gives,
    /// and no samples at all. Expected: no speed in each case. Why: a speed needs two moments with time between them,
    /// and it must never divide by zero.
    @Test("a window with one sample, or with no time between its samples, has no speed")
    func noTimeBetweenSamplesHasNoSpeed() {
        let single = [MiniScreenFlickSample(position: CGPoint(x: 50, y: 0), time: 1.00)]
        let frozen = [
            MiniScreenFlickSample(position: .zero, time: 1.00),
            MiniScreenFlickSample(position: CGPoint(x: 50, y: 0), time: 1.00)
        ]
        #expect(MiniScreenFlick.velocity(of: single, endingAt: 1.00) == .zero)
        #expect(MiniScreenFlick.velocity(of: frozen, endingAt: 1.00) == .zero)
        #expect(MiniScreenFlick.velocity(of: [], endingAt: 1.00) == .zero)
    }

    /// Input: velocities of 199.9 and 200 points a second to the right, and diagonals of (150, 150), a speed of about
    /// 212, and (100, 100), a speed of about 141. Expected: only a speed of 200 points a second or more coasts, and a
    /// diagonal is judged by its full speed. Why: 200 points a second is the threshold, and a diagonal flick must not
    /// be judged by one of its axes.
    @Test(
        "a lift coasts at 200 points a second or more, judged by its full speed",
        arguments: [
            (CGVector(dx: 199.9, dy: 0), false), (CGVector(dx: 200, dy: 0), true),
            (CGVector(dx: 150, dy: 150), true), (CGVector(dx: 100, dy: 100), false)
        ])
    func flickThreshold(velocity: CGVector, coasts: Bool) {
        #expect(MiniScreenFlick.startsCoast(velocity) == coasts)
    }

    /// Input: the finger moved 20 points right at 10.0000, 10.0005 and 10.0010 seconds, so the samples sit at 20, 40
    /// and 60 points, and the lift comes at 10.0011 seconds. Expected: no speed, because the samples span 0.001
    /// seconds, less than one frame at 60 Hz. Why: samples that arrive in one burst, as they do after a stall of the
    /// main thread, say nothing about how fast the finger moved, so the 40000 points a second their gap would read
    /// must not coast.
    @Test("samples that span less than one frame, as a burst after a stall, have no speed")
    func burstWithinOneFrameHasNoSpeed() {
        let samples = [
            MiniScreenFlickSample(position: CGPoint(x: 20, y: 0), time: 10.0000),
            MiniScreenFlickSample(position: CGPoint(x: 40, y: 0), time: 10.0005),
            MiniScreenFlickSample(position: CGPoint(x: 60, y: 0), time: 10.0010)
        ]
        #expect(MiniScreenFlick.velocity(of: samples, endingAt: 10.0011) == .zero)
    }

    /// Input: the finger moved 120 points right and 160 points down in 0.03 seconds, from 0.97 to 1.00 seconds, and
    /// lifted at 1.00 seconds. The speed is about 6667 points a second, above the 4000 maximum. Expected: the velocity
    /// is cut to 4000 points a second in the same direction, which is 2400 points a second right and 3200 down. Why: a
    /// reading from a burst of samples can grow without limit, and a coast must never run faster than the maximum.
    @Test("a speed above the maximum is cut to it, in the same direction")
    func fastSpeedIsCappedInItsDirection() {
        let samples = [
            MiniScreenFlickSample(position: .zero, time: 0.97),
            MiniScreenFlickSample(position: CGPoint(x: 120, y: 160), time: 1.00)
        ]
        let velocity = MiniScreenFlick.velocity(of: samples, endingAt: 1.00)
        #expect(abs(velocity.dx - 2400) < 1e-6)
        #expect(abs(velocity.dy - 3200) < 1e-6)
    }
}
