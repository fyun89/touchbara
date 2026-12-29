import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen notch rule")
struct MiniScreenNotchRuleTests {
    /// A rule for the right side with the 4 point threshold, the drag threshold the bar uses.
    static func rightRule() -> MiniScreenNotchRule {
        MiniScreenNotchRule(side: .right, threshold: 4)
    }

    /// A point on the notch, near the right edge of the screen.
    static let notchPoint = CGPoint(x: 1020, y: 300)
    /// A point on the hide control, below the grip on the right strip.
    static let hidePoint = CGPoint(x: 1020, y: 500)

    @Test("a tap on the notch shows the mini screen when the finger lifts")
    func notchTapShowsTheMiniScreen() {
        // Input: a touch down on the notch at (1020, 300) and a lift at the same point. Expected: nothing on
        // the touch down, and showMiniScreen on the lift.
        var rule = Self.rightRule()
        #expect(rule.began(at: Self.notchPoint, in: .notch).isEmpty)
        #expect(rule.ended(at: Self.notchPoint) == [.showMiniScreen])
    }

    @Test("a notch touch moved 4 points inward shows the mini screen at once and nothing more")
    func inwardMoveShowsOnceAtTheThreshold() {
        // Input: a touch down on the notch at (1020, 300), a move 4 points inward (left, on the right side) to
        // (1016, 300), a further move to (1010, 300) and a lift there. Expected: showMiniScreen on the 4 point
        // move, and nothing on the further move or on the lift.
        var rule = Self.rightRule()
        _ = rule.began(at: Self.notchPoint, in: .notch)
        #expect(rule.moved(to: CGPoint(x: 1016, y: 300)) == [.showMiniScreen])
        #expect(rule.moved(to: CGPoint(x: 1010, y: 300)).isEmpty)
        #expect(rule.ended(at: CGPoint(x: 1010, y: 300)).isEmpty)
    }

    @Test(
        "a notch touch that moved 4 points inward and came back to its start shows the mini screen only once")
    func returningToTheStartDoesNotShowAgain() {
        // Input: a touch down on the notch at (1020, 300), a move 4 points inward to (1016, 300), a move back to
        // (1020, 300), and a lift there. Expected: showMiniScreen on the 4 point move, and nothing on the return or on
        // the lift, although the lift is within 4 points of the start.
        var rule = Self.rightRule()
        _ = rule.began(at: Self.notchPoint, in: .notch)
        #expect(rule.moved(to: CGPoint(x: 1016, y: 300)) == [.showMiniScreen])
        #expect(rule.moved(to: Self.notchPoint).isEmpty)
        #expect(rule.ended(at: Self.notchPoint).isEmpty)
    }

    @Test("a notch touch moved 3 points inward is still a tap, so it shows the mini screen on lift")
    func threePointsInwardIsStillATap() {
        // Input: a touch down on the notch at (1020, 300), a move 3 points inward to (1017, 300) and a lift
        // there. Expected: nothing on the move, and showMiniScreen on the lift, since the touch stayed under
        // 4 points.
        var rule = Self.rightRule()
        _ = rule.began(at: Self.notchPoint, in: .notch)
        #expect(rule.moved(to: CGPoint(x: 1017, y: 300)).isEmpty)
        #expect(rule.ended(at: CGPoint(x: 1017, y: 300)) == [.showMiniScreen])
    }

    @Test("a notch touch moved outward, away from the panel, shows nothing")
    func outwardMoveShowsNothing() {
        // Input: a touch down on the notch at (1020, 300), a move 10 points outward to (1030, 300) and a lift
        // there. Expected: no command at any step, since the move is outward and too long to be a tap.
        var rule = Self.rightRule()
        _ = rule.began(at: Self.notchPoint, in: .notch)
        #expect(rule.moved(to: CGPoint(x: 1030, y: 300)).isEmpty)
        #expect(rule.ended(at: CGPoint(x: 1030, y: 300)).isEmpty)
    }

    @Test("on the left side the inward direction is to the right, so a move right shows the mini screen")
    func leftSideInwardIsRight() {
        // Input: a rule for the left side, a touch down on the notch at (4, 300) and a move 4 points right
        // to (8, 300). Expected: showMiniScreen on the move.
        var rule = MiniScreenNotchRule(side: .left, threshold: 4)
        _ = rule.began(at: CGPoint(x: 4, y: 300), in: .notch)
        #expect(rule.moved(to: CGPoint(x: 8, y: 300)) == [.showMiniScreen])
    }

    @Test("a tap on the hide control hides the mini screen when the finger lifts")
    func hideTapHidesTheMiniScreen() {
        // Input: a touch down on the hide control at (1020, 500) and a lift at the same point. Expected:
        // nothing on the touch down, and hideMiniScreen on the lift.
        var rule = Self.rightRule()
        #expect(rule.began(at: Self.hidePoint, in: .hide).isEmpty)
        #expect(rule.ended(at: Self.hidePoint) == [.hideMiniScreen])
    }

    @Test("a touch on the hide control that moves 10 points is not a tap, so it hides nothing")
    func hideDragHidesNothing() {
        // Input: a touch down on the hide control at (1020, 500), a move 10 points down to (1020, 510) and a
        // lift there. Expected: no command at any step.
        var rule = Self.rightRule()
        _ = rule.began(at: Self.hidePoint, in: .hide)
        #expect(rule.moved(to: CGPoint(x: 1020, y: 510)).isEmpty)
        #expect(rule.ended(at: CGPoint(x: 1020, y: 510)).isEmpty)
    }

    @Test("a hide-control touch moved 4 points inward shows nothing, on either side of the screen")
    func hideTouchMovedInwardShowsNothing() {
        // Input: on the right side, a touch down on the hide control at (1020, 500), a move 4 points
        // inward (left) to (1016, 500) and a lift there. On the left side, a touch down at (4, 500),
        // a move 4 points inward (right) to (8, 500) and a lift there. Expected: no command at any
        // step, since only a touch that began on the notch can show the mini screen.
        var right = Self.rightRule()
        _ = right.began(at: Self.hidePoint, in: .hide)
        #expect(right.moved(to: CGPoint(x: 1016, y: 500)).isEmpty)
        #expect(right.ended(at: CGPoint(x: 1016, y: 500)).isEmpty)

        var left = MiniScreenNotchRule(side: .left, threshold: 4)
        _ = left.began(at: CGPoint(x: 4, y: 500), in: .hide)
        #expect(left.moved(to: CGPoint(x: 8, y: 500)).isEmpty)
        #expect(left.ended(at: CGPoint(x: 8, y: 500)).isEmpty)
    }

    @Test("a touch that began on the map ignores the notch and the hide control it moves over")
    func mapOwnedTouchIgnoresTheNotchAndHide() {
        // Input: a touch down on the map at (1000, 300), a move 4 points inward to (996, 300), which would be
        // a show from the notch, then a move over the hide control to (1020, 500), and a lift there.
        // Expected: no command at any step, because the map owns the touch.
        var rule = Self.rightRule()
        _ = rule.began(at: CGPoint(x: 1000, y: 300), in: .map)
        #expect(rule.moved(to: CGPoint(x: 996, y: 300)).isEmpty)
        #expect(rule.moved(to: Self.hidePoint).isEmpty)
        #expect(rule.ended(at: Self.hidePoint).isEmpty)
    }

    @Test("a touch that began on the grip gives no hide and no show")
    func gripTouchGivesNoHideAndNoShow() {
        // Input: a touch down on the grip at (1020, 100), a move 10 points inward to (1010, 100) and a lift.
        // Expected: no command at any step. A grip drag resizes the map through the sizing rules, not here.
        var rule = Self.rightRule()
        _ = rule.began(at: CGPoint(x: 1020, y: 100), in: .grip)
        #expect(rule.moved(to: CGPoint(x: 1010, y: 100)).isEmpty)
        #expect(rule.ended(at: CGPoint(x: 1010, y: 100)).isEmpty)
    }

    @Test("a touch that began outside the panel and the notch gives no command")
    func outsideTouchGivesNoCommand() {
        // Input: a touch down at (500, 300), outside the panel and the notch, a move 10 points inward and a
        // lift. Expected: no command at any step.
        var rule = Self.rightRule()
        _ = rule.began(at: CGPoint(x: 500, y: 300), in: .outside)
        #expect(rule.moved(to: CGPoint(x: 490, y: 300)).isEmpty)
        #expect(rule.ended(at: CGPoint(x: 490, y: 300)).isEmpty)
    }

    @Test("a cancelled notch touch shows nothing, and a lift after the cancel does nothing")
    func cancelledNotchTouchShowsNothing() {
        // Input: a touch down on the notch, a cancel, then a lift at the same point. Expected: no command at
        // the cancel or the lift, since the cancelled touch is no longer a tap.
        var rule = Self.rightRule()
        _ = rule.began(at: Self.notchPoint, in: .notch)
        #expect(rule.cancelled().isEmpty)
        #expect(rule.ended(at: Self.notchPoint).isEmpty)
    }

    @Test("a swipe from the map to the screen edge stays a scroll and shows nothing")
    func swipeFromMapToEdgeStaysAScroll() throws {
        // Input: one touch down on the map at (100, 100), moved to (100, 200) and then to (255, 200), at the
        // right edge of the 256 point map, and lifted there. Expected: the notch rule gives no command at any
        // step. The map's touch rule gives beginSwipe for Safari at (400, 400), and endSwipe on the lift, so
        // the same touch is a scroll.
        let start = CGPoint(x: 100, y: 100)
        let down = CGPoint(x: 100, y: 200)
        let edge = CGPoint(x: 255, y: 200)
        let surface = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: false)
        var notch = Self.rightRule()
        var touch = MiniScreenTouchRule(projection: try MiniScreenTouchFixtures.projection(), threshold: 4)

        var notchCommands = notch.began(at: start, in: .map)
        notchCommands += notch.moved(to: down)
        notchCommands += notch.moved(to: edge)
        notchCommands += notch.ended(at: edge)
        #expect(notchCommands.isEmpty)

        var touchCommands = touch.began(at: start, on: surface)
        touchCommands += touch.moved(to: down, on: surface)
        touchCommands += touch.moved(to: edge, on: surface)
        touchCommands += touch.ended(at: edge, on: surface)
        #expect(
            touchCommands.first
                == .beginSwipe(target: MiniScreenTouchFixtures.safari, spot: CGPoint(x: 400, y: 400)))
        #expect(touchCommands.last == .endSwipe)
    }
}
