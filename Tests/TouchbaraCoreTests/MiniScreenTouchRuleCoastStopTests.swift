import CoreGraphics
import Testing

@testable import TouchbaraCore

/// A touch that stopped a coast is passed to `began` with `stoppedCoast` true. Its tap raises nothing, a drag from it
/// still swipes, and the next touch without the flag raises as usual. A plain tap during a coast only stops the
/// scrolling, and a drag from the same touch still swipes. The rule answers with commands only.
@Suite("mini screen touch rule after a coast stop")
struct MiniScreenTouchRuleCoastStopTests {
    @Test("a tap that stopped a coast raises nothing")
    func tapThatStoppedACoastRaisesNothing() throws {
        // Input: a finger goes down on a window and lifts without moving, and that touch stopped a coast.
        // Expected: no command, so the window is not raised. Why: a tap during a coast only stops the scrolling.
        var rule = MiniScreenTouchRule(projection: try MiniScreenTouchFixtures.projection(), threshold: 4)
        let surface = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: false)
        let point = CGPoint(x: 50, y: 50)
        _ = rule.began(at: point, on: surface, stoppedCoast: true)
        #expect(rule.ended(at: point, on: surface).isEmpty)
    }

    @Test("a drag from a touch that stopped a coast still swipes")
    func dragFromATouchThatStoppedACoastSwipes() throws {
        // Input: the same touch moves 20 map points down, past the threshold. Expected: the first command begins a
        // swipe on the window, and a scroll follows. Why: the stop covers the tap only, so a drag still scrolls.
        var rule = MiniScreenTouchRule(projection: try MiniScreenTouchFixtures.projection(), threshold: 4)
        let surface = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: false)
        _ = rule.began(at: CGPoint(x: 50, y: 50), on: surface, stoppedCoast: true)
        let commands = rule.moved(to: CGPoint(x: 50, y: 70), on: surface)
        #expect(commands.count == 2)
        guard let first = commands.first, case .beginSwipe(let swipeTarget, _) = first else {
            Issue.record("a drag from a coast-stop touch should begin a swipe, got \(commands)")
            return
        }
        #expect(swipeTarget == MiniScreenTouchFixtures.safari)
    }

    @Test("the next tap without the flag raises the window")
    func nextTapRaisesTheWindow() throws {
        // Input: a coast-stop touch is lifted, then a new touch with no coast to stop taps the same window.
        // Expected: the new tap raises the window. Why: the flag applies to the touch that stopped the coast only.
        var rule = MiniScreenTouchRule(projection: try MiniScreenTouchFixtures.projection(), threshold: 4)
        let surface = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: false)
        let point = CGPoint(x: 50, y: 50)
        _ = rule.began(at: point, on: surface, stoppedCoast: true)
        _ = rule.ended(at: point, on: surface)
        _ = rule.began(at: point, on: surface)
        #expect(rule.ended(at: point, on: surface) == [.raise(MiniScreenTouchFixtures.safari)])
    }
}
