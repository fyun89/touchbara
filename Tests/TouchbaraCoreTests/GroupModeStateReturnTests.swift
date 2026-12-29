import Foundation
import Testing

@testable import TouchbaraCore

/// The group id of `text`. A text that is not an id fails the test loudly and names it, so a typo in a test
/// id cannot pass quietly as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// The group ids of `texts`, in the order given.
private func groupIDs(_ texts: [String]) throws -> [GroupID] {
    try texts.map { try groupID($0) }
}

/// The policy a state runs with: `seconds` to wait, and `clicks` for what a counted press does.
private func policy(_ seconds: Int = 5, _ clicks: ReturnClicks = .one) -> ReturnPolicy {
    ReturnPolicy(seconds: seconds, clicks: clicks)
}

/// The set of pauses `reasons`, written as a literal so a test can compare the pauses of a timer with one.
private func pauses(_ reasons: ReturnPause...) -> Set<ReturnPause> {
    Set(reasons)
}

/// The state of the one view the bar shows, and the auto-return clock of a temporary view, which is any view
/// that is not the main view. Every test names the second it means, so no test waits for anything.
@Suite("A new state and the timer it holds")
struct GroupModeStateReturnStartTests {
    // Input: a state built with `GroupModeState(selected:)` alone, and one given a timer of its own.
    // Expected: the first holds `ReturnTimer()` exactly, with no run and no pause, and the second holds the
    // timer it was given. Why: the state owns the auto-return clock of a temporary view, and a clock nothing
    // started returns nothing, so a new state never sends a view back on its own.
    @Test("a new state holds a timer that is not running")
    func aNewStateHoldsATimerThatIsNotRunning() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let state = GroupModeState(selected: groups[0])
        #expect(state.returnTimer == ReturnTimer())
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.pauses.isEmpty)
        let given = ReturnTimer(policy: policy(5, .two))
        let injected = GroupModeState(selected: groups[0], returnTimer: given)
        #expect(injected.returnTimer == given)
    }

    // Input: `a`, `b` and a group that left the list selected, each with `a` as the main view, with fn up
    // and with fn held. Expected: only `b` is temporary, and fn never changes the answer. Why: a temporary
    // view is the effective group that is not the main view, and the bar is always on its selected group.
    @Test("a view is temporary when the selected group is not the main view")
    func aViewIsTemporaryWhenTheSelectedGroupIsNotTheMainView() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let gone = try groupID("gone")
        let onMain = GroupModeState(selected: groups[0])
        let onOther = GroupModeState(selected: groups[1])
        let removed = GroupModeState(selected: gone)
        let onOtherWithFn = GroupModeState(selected: groups[1], isFnHeld: true)
        let onMainWithFn = GroupModeState(selected: groups[0], isFnHeld: true)
        #expect(onMain.isTemporary(main: groups[0], in: groups) == false)
        #expect(onOther.isTemporary(main: groups[0], in: groups) == true)
        #expect(removed.effectiveSelected(in: groups) == groups[0])
        #expect(removed.isTemporary(main: groups[0], in: groups) == false)
        #expect(onOtherWithFn.isTemporary(main: groups[0], in: groups) == true)
        #expect(onMainWithFn.isTemporary(main: groups[0], in: groups) == false)
    }
}

/// Bringing the timer in step with the view on screen and with the policy of the config, after every change
/// of the selected group, of the groups or of the config.
@Suite("Keeping the timer in step with the view")
struct GroupModeStateSyncTests {
    // Input: `sync` at 100 on `a`, then `select(b)` and `sync` at 100 again, both with the default policy.
    // Expected: no run on the main view, and a run on `b` that expires at 105 and not at 104.9. Why: only a
    // temporary view waits for a return, and its deadline is the sync time plus the seconds of the policy.
    @Test("syncing a temporary view starts the countdown a policy away")
    func syncingATemporaryViewStartsTheCountdownAPolicyAway() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105) == true)
    }

    // Input: `sync` at 100 on `b`, then `select(a)` and `sync` at 101 on the main view. Expected: the timer
    // is not running any more. Why: a view back on the main view has nothing to return, so the run ends as
    // soon as the bar is on the main view.
    @Test("a view back on the main view ends the run")
    func aViewBackOnTheMainViewEndsTheRun() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        #expect(state.returnTimer.isRunning == true)
        state.select(groups[0])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 101)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
    }

    // Input: `sync` at 100 on `b` and a second `sync` at 103 on the same view. Expected: the countdown still
    // expires at 105 and not at 104.9. Why: the sync only brings the timer in step with the view, so a
    // second sync of a running countdown must not push the return further away.
    @Test("a second sync keeps the first deadline")
    func aSecondSyncKeepsTheFirstDeadline() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.sync(main: groups[0], in: groups, policy: policy(), now: 103)
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false)
        #expect(state.returnTimer.hasExpired(at: 105) == true)
    }

    // Input: `sync` at 100 with the default policy and then at 103 with a ten second policy, both on `b`.
    // Expected: the ten second policy stored, and the countdown expiring at 113 and not at 112.9. Why: the
    // settings a user picks take a whole new wait to act, so a changed policy restarts the countdown in full.
    @Test("syncing a changed policy restarts the countdown in full")
    func syncingAChangedPolicyRestartsTheCountdownInFull() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.sync(main: groups[0], in: groups, policy: policy(10), now: 103)
        #expect(state.returnTimer.policy == policy(10))
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 112.9) == false)
        #expect(state.returnTimer.hasExpired(at: 113) == true)
    }

    // Input: `sync` at 100 on `b` with the `.off` policy. Expected: the policy stored and the timer not
    // running. Why: `.off` never returns a view on its own, so a temporary view under it stays until the user
    // changes the view.
    @Test("syncing a temporary view with the off policy leaves the timer still")
    func syncingATemporaryViewWithTheOffPolicyLeavesTheTimerStill() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(5, .off), now: 100)
        #expect(state.returnTimer.policy == policy(5, .off))
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
    }
}

/// A press on the bar and the clock tick, both of which answer what happened to the view on screen.
@Suite("A press and a tick on the bar")
struct GroupModeStatePressedTests {
    // Input: a run on `b` started at 100 with one click, then a counted press at 101. Expected:
    // `.returnToMain`, `a` selected and on screen again, and the timer not running. Why: the press is the
    // click that returns the view, so the state goes back itself and the clock has nothing left to do.
    @Test("a counted press on a temporary view returns to the main view")
    func aCountedPressOnATemporaryViewReturnsToTheMainView() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        let outcome = state.pressed(counted: true, main: groups[0], in: groups, now: 101)
        #expect(outcome == .returnToMain)
        #expect(state.selected == groups[0])
        #expect(state.returnTimer.isRunning == false)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
    }

    // Input: the main view `a` synced at 100, then a counted press at 101. Expected: `.stay`, `a` still
    // selected and the timer still not running. Why: the main view is never temporary, so a press on it has
    // nothing to return and leaves the whole state as it was.
    @Test("a press on the main view stays")
    func aPressOnTheMainViewStays() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        let outcome = state.pressed(counted: true, main: groups[0], in: groups, now: 101)
        #expect(outcome == .stay)
        #expect(state.selected == groups[0])
        #expect(state.isTemporary(main: groups[0], in: groups) == false)
        #expect(state.returnTimer.isRunning == false)
    }

    // Input: a run on `b` started at 100 with one click, then an uncounted press at 101, which is what the
    // switch button and the pin do. Expected: `.stay`, `b` still selected and the deadline moved to 106.
    // Why: an uncounted press is not a click on the view, so it only keeps the view a little longer.
    @Test("an uncounted press keeps the view and moves the deadline")
    func anUncountedPressKeepsTheViewAndMovesTheDeadline() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        let outcome = state.pressed(counted: false, main: groups[0], in: groups, now: 101)
        #expect(outcome == .stay)
        #expect(state.selected == groups[1])
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 105.9) == false)
        #expect(state.returnTimer.hasExpired(at: 106) == true)
    }

    // Input: a run on `b` at 100 with two clicks, then counted presses at 101 and at 102. Expected: the first
    // is `.stay` with `b` still selected and the deadline at 106, and the second `.returnToMain` with `a`
    // selected. Why: two clicks are the limit, so the first only restarts the countdown and the second is the
    // one that sends the view back.
    @Test("two clicks are needed to return a temporary view")
    func twoClicksAreNeededToReturnATemporaryView() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(5, .two), now: 100)
        let first = state.pressed(counted: true, main: groups[0], in: groups, now: 101)
        #expect(first == .stay)
        #expect(state.selected == groups[1])
        #expect(state.returnTimer.hasExpired(at: 105.9) == false)
        #expect(state.returnTimer.hasExpired(at: 106) == true)
        let second = state.pressed(counted: true, main: groups[0], in: groups, now: 102)
        #expect(second == .returnToMain)
        #expect(state.selected == groups[0])
    }

    // Input: a run on `b` started at 100, with a `tick` at 104.9 and at 105, and a `tick` back on the main
    // view. Expected: `.stay` at 104.9, then `.returnToMain` at 105 with `a` selected and the timer stopped,
    // and `.stay` on the main view. Why: the tick is the clock running out, and only a temporary view goes
    // back to the main view.
    @Test("the tick that finds the countdown expired returns the view")
    func theTickThatFindsTheCountdownExpiredReturnsTheView() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        let early = state.tick(main: groups[0], in: groups, now: 104.9)
        #expect(early == .stay)
        #expect(state.selected == groups[1])
        let late = state.tick(main: groups[0], in: groups, now: 105)
        #expect(late == .returnToMain)
        #expect(state.selected == groups[0])
        #expect(state.returnTimer.isRunning == false)
        let onMain = state.tick(main: groups[0], in: groups, now: 1000)
        #expect(onMain == .stay)
        #expect(state.selected == groups[0])
    }
}

/// What holds the countdown of a temporary view still: fn, the pointer on the bar, a field being typed in
/// and a finger on a slider. Each of them ends in its own setter, and the last one ending starts the
/// countdown again in full.
@Suite("What pauses the return of a temporary view")
struct GroupModeStatePauseTests {
    // Input: a run on `b` started at 100, fn held at 101 and released at 200, with a `tick` in between and
    // after it. Expected: fn held with `b` selected and no return at 1000, then `.stay` at 204.9 and
    // `.returnToMain` at 205. Why: fn is a pause of the return, and a view waits a whole policy after the
    // last pause ends.
    @Test("holding fn pauses the return of a temporary view")
    func holdingFnPausesTheReturnOfATemporaryView() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.setFnHeld(true, now: 101)
        #expect(state.isFnHeld == true)
        #expect(state.selected == groups[1])
        #expect(state.returnTimer.pauses == pauses(.fn))
        let held = state.tick(main: groups[0], in: groups, now: 1000)
        #expect(held == .stay)
        state.setFnHeld(false, now: 200)
        let soon = state.tick(main: groups[0], in: groups, now: 204.9)
        #expect(soon == .stay)
        let late = state.tick(main: groups[0], in: groups, now: 205)
        #expect(late == .returnToMain)
        #expect(state.selected == groups[0])
        var plain = GroupModeState(selected: groups[0])
        plain.select(groups[1])
        plain.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        plain.setFnHeld(true)
        #expect(plain.isFnHeld == true)
        #expect(plain.returnTimer.pauses.isEmpty)
        let unpaused = plain.tick(main: groups[0], in: groups, now: 1000)
        #expect(unpaused == .returnToMain)
    }

    // Input: a run on `b` started at 100, the pointer on the bar at 101 and off it again at 200, with a
    // `tick` in between and after it. Expected: `.stay` while the pointer is on the bar, `.stay` at 204.9
    // and `.returnToMain` at 205 once it left. Why: the pointer on the bar holds the return, and the view
    // waits a whole policy after the pointer left.
    @Test("the pointer on the bar pauses the return until it leaves")
    func thePointerOnTheBarPausesTheReturnUntilItLeaves() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.setPointerOnBar(true, now: 101)
        #expect(state.returnTimer.pauses == pauses(.pointer))
        let held = state.tick(main: groups[0], in: groups, now: 1000)
        #expect(held == .stay)
        state.setPointerOnBar(false, now: 200)
        #expect(state.returnTimer.pauses.isEmpty)
        let soon = state.tick(main: groups[0], in: groups, now: 204.9)
        #expect(soon == .stay)
        let late = state.tick(main: groups[0], in: groups, now: 205)
        #expect(late == .returnToMain)
        #expect(state.selected == groups[0])
    }

    // Input: a run on `b` started at 100, a field opened for editing at 101 and closed again at 200, with a
    // `tick` in between and after it. Expected: `.stay` while the field is open, `.stay` at 204.9 and
    // `.returnToMain` at 205 once it closed. Why: typing in a field is work on the view, so the return waits
    // for the whole policy after the field closed.
    @Test("an open edit field pauses the return until it closes")
    func anOpenEditFieldPausesTheReturnUntilItCloses() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.setEditing(true, now: 101)
        #expect(state.returnTimer.pauses == pauses(.editing))
        let held = state.tick(main: groups[0], in: groups, now: 1000)
        #expect(held == .stay)
        state.setEditing(false, now: 200)
        #expect(state.returnTimer.pauses.isEmpty)
        let soon = state.tick(main: groups[0], in: groups, now: 204.9)
        #expect(soon == .stay)
        let late = state.tick(main: groups[0], in: groups, now: 205)
        #expect(late == .returnToMain)
        #expect(state.selected == groups[0])
    }

    // Input: a run on `b` started at 100, a finger on a slider at 101 with a `tick` at 1000, and the
    // release at 102. Expected: `.stay` while the finger is down and `.returnToMain` from the release,
    // with `a` selected and the timer stopped. Why: a slider pauses the return while it is held, and its
    // release is one counted press, which is the click that returns a one click view.
    @Test("a finger on a slider pauses the return and its release returns the view")
    func aFingerOnASliderPausesTheReturnAndItsReleaseReturnsTheView() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.sliderPressed(now: 101)
        #expect(state.returnTimer.pauses == pauses(.slider))
        let held = state.tick(main: groups[0], in: groups, now: 1000)
        #expect(held == .stay)
        let released = state.sliderReleased(main: groups[0], in: groups, now: 102)
        #expect(released == .returnToMain)
        #expect(state.selected == groups[0])
        #expect(state.returnTimer.isRunning == false)
        #expect(state.returnTimer.pauses.isEmpty)
    }

    // Input: a run on `b` at 100 with two clicks, a finger on a slider at 101 and its release at 150.
    // Expected: `.stay` from the release, no pause left, and the deadline at 155. Why: a release is one
    // counted press, so with two clicks it only restarts the countdown in full from the release.
    @Test("the first release of two clicks restarts the countdown from the release")
    func theFirstReleaseOfTwoClicksRestartsTheCountdownFromTheRelease() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(5, .two), now: 100)
        state.sliderPressed(now: 101)
        let released = state.sliderReleased(main: groups[0], in: groups, now: 150)
        #expect(released == .stay)
        #expect(state.selected == groups[1])
        #expect(state.returnTimer.pauses.isEmpty)
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 154.9) == false)
        #expect(state.returnTimer.hasExpired(at: 155) == true)
    }
}

/// The state going back to the main view by itself, whether the bar asks for it or the clock ran out, and
/// what a view that comes back starts with.
@Suite("Going back to the main view")
struct GroupModeStateReturnToMainTests {
    // Input: a run on `b` started at 100 with the pointer on the bar and fn held, then `returnToMain`.
    // Expected: `a` selected, the timer not running, and fn and both pauses left as they were. Why: going
    // back is a change of view only, so the pauses outlive the view they held, as they do when a pointer
    // leaves the bar after the view went back.
    @Test("returning to the main view stops the timer and keeps fn and the pauses")
    func returningToTheMainViewStopsTheTimerAndKeepsFnAndThePauses() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.setPointerOnBar(true, now: 101)
        state.setFnHeld(true, now: 101)
        state.returnToMain(main: groups[0], in: groups)
        #expect(state.selected == groups[0])
        #expect(state.returnTimer.isRunning == false)
        #expect(state.isFnHeld == true)
        #expect(state.returnTimer.pauses == pauses(.pointer, .fn))
    }

    // Input: a run on `b` at 100 with two clicks, one counted press at 101 and a second one at 150 that
    // returns the view, then `select(c)` and a new `sync` at 200 with a counted press at 201. Expected: the
    // new run waits a whole five seconds and its first counted press is `.stay`. Why: a run after a return
    // starts clean, so the clicks counted by the view that already went back do not carry over.
    @Test("a new run after a return starts clean")
    func aNewRunAfterAReturnStartsClean() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(5, .two), now: 100)
        let first = state.pressed(counted: true, main: groups[0], in: groups, now: 101)
        #expect(first == .stay)
        let back = state.pressed(counted: true, main: groups[0], in: groups, now: 150)
        #expect(back == .returnToMain)
        #expect(state.selected == groups[0])
        state.select(groups[2])
        state.sync(main: groups[0], in: groups, policy: policy(5, .two), now: 200)
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false)
        #expect(state.returnTimer.hasExpired(at: 205) == true)
        let afterReturn = state.pressed(counted: true, main: groups[0], in: groups, now: 201)
        #expect(afterReturn == .stay)
        #expect(state.selected == groups[2])
    }
}
