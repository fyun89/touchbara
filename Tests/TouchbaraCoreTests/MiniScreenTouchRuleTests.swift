import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen touch rule")
struct MiniScreenTouchRuleTests {
    /// A rule on the test projection with a 4 point threshold, the drag threshold the bar uses.
    static func rule() throws -> MiniScreenTouchRule {
        MiniScreenTouchRule(projection: try MiniScreenTouchFixtures.projection(), threshold: 4)
    }

    /// A surface where a touch lands on Safari and nothing covers it.
    static let open = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: false)

    /// A surface where a touch lands on Safari and a window above it covers the spot, so the swipe is trail only.
    static let covered = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: true)

    /// The screen spot of map point (100, 100): (400, 400) on the test projection.
    static let spotAt100 = CGPoint(x: 400, y: 400)

    @Test("a tap raises the outline it lands on when the finger lifts, and a small move raises nothing")
    func tapRaisesOnLift() throws {
        // Input: a touch down at map point (100, 100), a move to (102, 101), about 2.2 points, and a lift
        // there. Expected: nothing on the touch down or the move, and one raise of Safari on the lift.
        var rule = try Self.rule()
        let down = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        let moved = rule.moved(to: CGPoint(x: 102, y: 101), on: Self.open)
        let lifted = rule.ended(at: CGPoint(x: 102, y: 101), on: Self.open)
        #expect(down.isEmpty)
        #expect(moved.isEmpty)
        #expect(lifted == [.raise(MiniScreenTouchFixtures.safari)])
    }

    @Test("a lift exactly 4 points from the touch down is a swipe, so it raises nothing")
    func liftAtTheThresholdIsASwipe() throws {
        // Input: a touch down at map point (100, 100) and a lift at (100, 104), 4 points away, with no move
        // between them. Expected: beginSwipe for Safari at (400, 400), a scroll of (0, 16) and endSwipe, and no
        // raise. A tap must stay under the threshold, so the edge itself is a swipe.
        var rule = try Self.rule()
        var all = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        all += rule.ended(at: CGPoint(x: 100, y: 104), on: Self.open)
        #expect(
            all == [
                .beginSwipe(target: MiniScreenTouchFixtures.safari, spot: Self.spotAt100),
                .scroll(delta: CGVector(dx: 0, dy: 16)),
                .endSwipe
            ])
    }

    @Test("a tap on empty ground raises nothing")
    func tapOnEmptyGroundRaisesNothing() throws {
        // Input: a tap at map point (100, 100) where no window lies. Expected: no command at all.
        var rule = try Self.rule()
        let empty = StubTouchSurface(hit: nil, covered: false)
        var all = rule.began(at: CGPoint(x: 100, y: 100), on: empty)
        all += rule.ended(at: CGPoint(x: 100, y: 100), on: empty)
        #expect(all.isEmpty)
    }

    @Test("a tap on a covered spot still raises the outline it lands on")
    func tapOnCoveredSpotStillRaises() throws {
        // Input: a tap on Safari whose spot a window above covers. Expected: one raise of Safari, since
        // covering only stops swipes.
        var rule = try Self.rule()
        let covered = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: true)
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: covered)
        let lifted = rule.ended(at: CGPoint(x: 100, y: 100), on: covered)
        #expect(lifted == [.raise(MiniScreenTouchFixtures.safari)])
    }

    @Test("a swipe starts at the 4 point crossing, with its spot fixed at the touch-down point")
    func swipeStartsAtTheCrossing() throws {
        // Input: a touch down at map point (100, 100), a move to (100, 103), which is 3 points and not yet a
        // swipe, and then a move to (100, 104), which is 4 points. Expected: nothing and no swipe after the
        // 3 point move. Then beginSwipe for Safari at the spot (400, 400) of the touch-down point, and a
        // scroll of (0, 16): the 4 point movement times the scale of 4.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        let early = rule.moved(to: CGPoint(x: 100, y: 103), on: Self.open)
        #expect(early.isEmpty)
        #expect(rule.swipe == .none)
        let crossing = rule.moved(to: CGPoint(x: 100, y: 104), on: Self.open)
        #expect(
            crossing == [
                .beginSwipe(target: MiniScreenTouchFixtures.safari, spot: Self.spotAt100),
                .scroll(delta: CGVector(dx: 0, dy: 16))
            ])
        #expect(rule.swipe == .scrolling)
    }

    @Test("a swipe that crosses far from the touch down keeps the touch-down spot")
    func farCrossingKeepsTheTouchDownSpot() throws {
        // Input: a touch down at map point (100, 100) and one move to (120, 100), 20 points to the right.
        // Expected: beginSwipe at the touch-down spot (400, 400), not at the crossing point, and a scroll of
        // (80, 0), the whole movement times the scale of 4, so the content has no lag behind the finger.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        let crossing = rule.moved(to: CGPoint(x: 120, y: 100), on: Self.open)
        #expect(
            crossing == [
                .beginSwipe(target: MiniScreenTouchFixtures.safari, spot: Self.spotAt100),
                .scroll(delta: CGVector(dx: 80, dy: 0))
            ])
    }

    @Test("a swipe scrolls by the finger's movement times the scale, in the finger's direction")
    func scrollFollowsTheFinger() throws {
        // Input: after the swipe starts at (100, 104), moves to (100, 110) and then to (96, 110): a 6 point
        // move down and a 4 point move left. Expected: scrolls of (0, 24) and (-16, 0), the movements times
        // the scale of 4.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        _ = rule.moved(to: CGPoint(x: 100, y: 104), on: Self.open)
        let down = rule.moved(to: CGPoint(x: 100, y: 110), on: Self.open)
        let left = rule.moved(to: CGPoint(x: 96, y: 110), on: Self.open)
        #expect(down == [.scroll(delta: CGVector(dx: 0, dy: 24))])
        #expect(left == [.scroll(delta: CGVector(dx: -16, dy: 0))])
    }

    @Test("the scrolls of a swipe add up to the finger's total movement, and the lift ends the swipe")
    func scrollsAddUpToTheTotalMovement() throws {
        // Input: a swipe from map point (100, 100) through (100, 104), (104, 110) and (120, 80), then a lift
        // at (120, 80). Expected: three scrolls that add up to (80, -80), the total movement of (20, -20)
        // times the scale of 4, and a final endSwipe. The lift is at the last point, so it adds no scroll.
        var rule = try Self.rule()
        var all = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        all += rule.moved(to: CGPoint(x: 100, y: 104), on: Self.open)
        all += rule.moved(to: CGPoint(x: 104, y: 110), on: Self.open)
        all += rule.moved(to: CGPoint(x: 120, y: 80), on: Self.open)
        all += rule.ended(at: CGPoint(x: 120, y: 80), on: Self.open)
        let deltas = all.compactMap { command -> CGVector? in
            if case .scroll(let delta) = command { return delta }
            return nil
        }
        #expect(deltas.count == 3)
        #expect(deltas.reduce(0) { $0 + $1.dx } == 80)
        #expect(deltas.reduce(0) { $0 + $1.dy } == -80)
        #expect(all.last == .endSwipe)
    }

    @Test("a lift after an accepted swipe ends it with endSwipe and never raises the window")
    func liftAfterSwipeDoesNotRaise() throws {
        // Input: a swipe on Safari with a 10 point move, then a lift at the same point. Expected: the lift
        // gives endSwipe only, and no raise.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        _ = rule.moved(to: CGPoint(x: 100, y: 110), on: Self.open)
        #expect(rule.ended(at: CGPoint(x: 100, y: 110), on: Self.open) == [.endSwipe])
    }

    @Test("a lift past the last move scrolls the rest of the movement before the swipe ends")
    func liftPastTheLastMoveScrollsTheRest() throws {
        // Input: a touch down at map point (100, 100), a move to (100, 110) that starts the swipe,
        // and a lift at (100, 118), 8 points further. Expected: on the move, beginSwipe and a scroll
        // of (0, 40). On the lift, a scroll of (0, 32), the 8 point step times the scale of 4, then
        // endSwipe. Why: the last 8 points must reach the content, or it stays 32 screen points short.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        let movedOnce = rule.moved(to: CGPoint(x: 100, y: 110), on: Self.open)
        let lifted = rule.ended(at: CGPoint(x: 100, y: 118), on: Self.open)
        #expect(
            movedOnce == [
                .beginSwipe(target: MiniScreenTouchFixtures.safari, spot: Self.spotAt100),
                .scroll(delta: CGVector(dx: 0, dy: 40))
            ])
        #expect(lifted == [.scroll(delta: CGVector(dx: 0, dy: 32)), .endSwipe])
    }

    @Test("a touch that jumps straight past the threshold to the lift is a swipe, not a tap")
    func jumpToLiftIsASwipe() throws {
        // Input: a touch down at (100, 100) and a lift at (100, 120) with no move between them. Expected:
        // beginSwipe for Safari at (400, 400), a scroll of (0, 80) and endSwipe, and no raise.
        var rule = try Self.rule()
        var all = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        all += rule.ended(at: CGPoint(x: 100, y: 120), on: Self.open)
        #expect(
            all == [
                .beginSwipe(target: MiniScreenTouchFixtures.safari, spot: Self.spotAt100),
                .scroll(delta: CGVector(dx: 0, dy: 80)),
                .endSwipe
            ])
    }

    @Test("a covered spot gives no beginSwipe and no scroll, and the swipe shows only its trail")
    func coveredSwipeShowsOnlyTheTrail() throws {
        // Input: a swipe on Safari whose spot a window above covers: a move of 4 points, then to 10 points
        // from the touch down, then a lift. Expected: no command at any step. The swipe state reads trailOnly
        // while the finger is down, and none after the lift.
        var rule = try Self.rule()
        let covered = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: true)
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: covered)
        let crossing = rule.moved(to: CGPoint(x: 100, y: 104), on: covered)
        let further = rule.moved(to: CGPoint(x: 100, y: 110), on: covered)
        #expect(crossing.isEmpty)
        #expect(further.isEmpty)
        #expect(rule.swipe == .trailOnly)
        #expect(rule.ended(at: CGPoint(x: 100, y: 110), on: covered).isEmpty)
        #expect(rule.swipe == .none)
    }

    @Test("a swipe on empty ground shows only its trail and sends nothing")
    func swipeOnEmptyGroundShowsOnlyTheTrail() throws {
        // Input: a swipe that starts on ground where no window lies: a move of 4 points, then a lift.
        // Expected: no command, and the swipe state reads trailOnly until the lift.
        var rule = try Self.rule()
        let empty = StubTouchSurface(hit: nil, covered: false)
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: empty)
        #expect(rule.moved(to: CGPoint(x: 100, y: 104), on: empty).isEmpty)
        #expect(rule.swipe == .trailOnly)
        #expect(rule.ended(at: CGPoint(x: 100, y: 104), on: empty).isEmpty)
    }

    @Test("a covered or empty-ground touch that jumps to a lift sends no command at all")
    func coveredOrEmptyJumpToLiftSendsNothing() throws {
        // Input: a touch down at map point (100, 100) on a covered spot, then on empty ground, each
        // followed by a lift at (120, 100), 20 points away, with no move between. Expected: no command
        // at any step in either case, and the swipe state back to none. A swipe there never begins,
        // so it never ends either.
        var rule = try Self.rule()
        let covered = StubTouchSurface(hit: MiniScreenTouchFixtures.safari, covered: true)
        var coveredCommands = rule.began(at: CGPoint(x: 100, y: 100), on: covered)
        coveredCommands += rule.ended(at: CGPoint(x: 120, y: 100), on: covered)
        #expect(coveredCommands.isEmpty)
        #expect(rule.swipe == .none)

        let empty = StubTouchSurface(hit: nil, covered: false)
        var emptyCommands = rule.began(at: CGPoint(x: 100, y: 100), on: empty)
        emptyCommands += rule.ended(at: CGPoint(x: 120, y: 100), on: empty)
        #expect(emptyCommands.isEmpty)
        #expect(rule.swipe == .none)
    }

    @Test("a cancelled swipe ends with cancelSwipe, raises nothing and clears the swipe state")
    func cancelledSwipeEndsWithoutARaise() throws {
        // Input: a swipe on Safari that has started, then a cancel. Expected: cancelSwipe only, and the swipe
        // state back to none. Why: a swipe cut short ends its scroll without a coast, so it has its own command.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        _ = rule.moved(to: CGPoint(x: 100, y: 104), on: Self.open)
        #expect(rule.cancelled() == [.cancelSwipe])
        #expect(rule.swipe == .none)
    }

    @Test("a cancel of a swipe that is trail only sends nothing, since no scroll began to end")
    func cancelOfTrailOnlySwipeSendsNothing() throws {
        // Input: a touch down on Safari under a covering window, then a move of 10 map points, past the threshold,
        // so the swipe is trail only, then a cancel. Expected: the swipe is trail only before the cancel, the cancel
        // gives no command, and the swipe state is none after it.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.covered)
        _ = rule.moved(to: CGPoint(x: 100, y: 110), on: Self.covered)
        #expect(rule.swipe == .trailOnly)
        #expect(rule.cancelled().isEmpty)
        #expect(rule.swipe == .none)
    }

    @Test("a lift after a cancel sends nothing, so the cancelled swipe is not ended twice or raised")
    func liftAfterCancelDoesNothing() throws {
        // Input: an accepted swipe on Safari is cancelled, then the finger lifts at the same point. Expected: the
        // cancel gives cancelSwipe only, and the lift gives no command at all, so no endSwipe follows and no window
        // is raised.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        _ = rule.moved(to: CGPoint(x: 100, y: 110), on: Self.open)
        #expect(rule.cancelled() == [.cancelSwipe])
        #expect(rule.ended(at: CGPoint(x: 100, y: 110), on: Self.open).isEmpty)
    }

    @Test("a cancelled tap raises nothing")
    func cancelledTapRaisesNothing() throws {
        // Input: a touch down on Safari, then a cancel before any lift. Expected: no command.
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        #expect(rule.cancelled().isEmpty)
    }

    @Test("a second touch while one is down is ignored, and the first touch keeps its spot")
    func secondTouchIsIgnored() throws {
        // Input: a touch down at (100, 100), a second touch down at (300, 300), then the first touch moves
        // 4 points. Expected: nothing for the second touch, and the swipe still begins on Safari at the first
        // touch's spot, (400, 400).
        var rule = try Self.rule()
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        let second = rule.began(at: CGPoint(x: 300, y: 300), on: Self.open)
        let crossing = rule.moved(to: CGPoint(x: 100, y: 104), on: Self.open)
        #expect(second.isEmpty)
        #expect(crossing.first == .beginSwipe(target: MiniScreenTouchFixtures.safari, spot: Self.spotAt100))
    }

    @Test("moves, lifts and cancels with no touch down do nothing")
    func eventsWithoutATouchDoNothing() throws {
        // Input: a move, a lift and a cancel on an idle rule. Expected: no command, and no swipe.
        var rule = try Self.rule()
        #expect(rule.moved(to: CGPoint(x: 10, y: 10), on: Self.open).isEmpty)
        #expect(rule.ended(at: CGPoint(x: 10, y: 10), on: Self.open).isEmpty)
        #expect(rule.cancelled().isEmpty)
        #expect(rule.swipe == .none)
    }

    @Test(
        "the gesture commands are raise, beginSwipe, scroll, endSwipe and cancelSwipe, and never a click or a key"
    )
    func gestureCommandsHaveNoClickOrKey() throws {
        // Input: a tap on Safari, then a swipe on Safari with a move and a lift. Expected: four commands, each
        // one of the five the touch rule may send. The command enum has no click or key case, so a click or
        // a key cannot come out of a gesture.
        var rule = try Self.rule()
        var all = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        all += rule.ended(at: CGPoint(x: 101, y: 100), on: Self.open)
        _ = rule.began(at: CGPoint(x: 100, y: 100), on: Self.open)
        all += rule.moved(to: CGPoint(x: 100, y: 110), on: Self.open)
        all += rule.ended(at: CGPoint(x: 100, y: 110), on: Self.open)
        #expect(all.count == 4)
        let gestureOnly = all.allSatisfy { command in
            switch command {
            case .raise, .beginSwipe, .scroll, .endSwipe, .cancelSwipe: return true
            case .showMiniScreen, .hideMiniScreen, .resize: return false
            }
        }
        #expect(gestureOnly)
    }
}
