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

/// The three groups of these tests: `a` the main view, `b` the temporary view and `c` the group no test
/// starts on.
private func theGroups() throws -> [GroupID] {
    try groupIDs(["a", "b", "c"])
}

/// The policy a state runs with: `seconds` to wait, and `clicks` for what a counted press does.
private func policy(_ seconds: Int = 5, _ clicks: ReturnClicks = .one) -> ReturnPolicy {
    ReturnPolicy(seconds: seconds, clicks: clicks)
}

/// The set of pauses `reasons`, written as a literal so a test can compare the pauses of a timer with one.
private func pauses(_ reasons: ReturnPause...) -> Set<ReturnPause> {
    Set(reasons)
}

/// The state of the temporary view `b`: `a` selected first, then `b`, then a `sync` of the five second
/// policy at `now`, so `b` waits until `now` plus 5 seconds while no pause holds it.
private func temporaryState(in groups: [GroupID], at now: TimeInterval) -> GroupModeState {
    var state = GroupModeState(selected: groups[0])
    state.select(groups[1])
    state.sync(main: groups[0], in: groups, policy: policy(5, .one), now: now)
    return state
}

/// The group picker holding the return of a temporary view still, and the full return time starting again
/// once the picker closes.
@Suite("The group picker holding the return of a temporary view")
struct GroupModePickerPauseTests {
    /// Input: a new state with `b` selected and no sync at all, opened with `setPickerOpen(true, now: 10)`
    /// and closed at 11. Expected: the picker is the only pause while it is open, `selected` and `isFnHeld`
    /// are as they were, the pause is gone once it closes, and the timer never runs. Why: the picker holds
    /// the return like every other pause, and a timer nothing started returns nothing on its own.
    @Test("opening the picker records only the picker pause")
    func openingThePickerRecordsOnlyThePickerPause() throws {
        let groups = try theGroups()
        var state = GroupModeState(selected: groups[1])
        state.setPickerOpen(true, now: 10)
        #expect(state.returnTimer.pauses == pauses(.picker))
        #expect(state.selected == groups[1])
        #expect(state.isFnHeld == false)
        #expect(state.returnTimer.isRunning == false)
        state.setPickerOpen(false, now: 11)
        #expect(state.returnTimer.pauses.isEmpty)
        #expect(state.returnTimer.isRunning == false)
    }

    /// Input: the temporary view `b` synced at 100, the picker opened at 101 and a `tick` at 1000. Expected:
    /// `.stay`, `b` still selected, the timer still running and not expired at 1000. Why: while the picker
    /// is open a temporary view never returns on its own, and the clock keeps running so it can start again
    /// once the picker closes.
    @Test("a temporary view held while the picker is open never returns")
    func aTemporaryViewHeldWhileThePickerIsOpenNeverReturns() throws {
        let groups = try theGroups()
        var state = temporaryState(in: groups, at: 100)
        state.setPickerOpen(true, now: 101)
        let outcome = state.tick(main: groups[0], in: groups, now: 1000)
        #expect(outcome == .stay)
        #expect(state.selected == groups[1])
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
    }

    /// Input: the temporary view synced at 100, the picker opened at 101 and closed at 200. Expected: not
    /// expired at 204.9 and expired at 205, `.stay` at 204.9 with `b` selected, and `.returnToMain` at 205
    /// with `a` selected in a second state. Why: the picker holds the countdown, so closing it starts the
    /// whole return time again instead of letting the deadline of the sync run out.
    @Test("closing the picker starts the full return time again")
    func closingThePickerStartsTheFullReturnTimeAgain() throws {
        let groups = try theGroups()
        var state = temporaryState(in: groups, at: 100)
        state.setPickerOpen(true, now: 101)
        state.setPickerOpen(false, now: 200)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false)
        #expect(state.returnTimer.hasExpired(at: 205) == true)
        var soon = temporaryState(in: groups, at: 100)
        soon.setPickerOpen(true, now: 101)
        soon.setPickerOpen(false, now: 200)
        let early = soon.tick(main: groups[0], in: groups, now: 204.9)
        #expect(early == .stay)
        #expect(soon.selected == groups[1])
        var late = temporaryState(in: groups, at: 100)
        late.setPickerOpen(true, now: 101)
        late.setPickerOpen(false, now: 200)
        let returned = late.tick(main: groups[0], in: groups, now: 205)
        #expect(returned == .returnToMain)
        #expect(late.selected == groups[0])
    }

    /// Input: the temporary view synced at 100, the picker opened at 101 and closed at 104, one second
    /// before the deadline the sync had set. Expected: not expired at 105 and expired at 109. Why: the
    /// close puts the deadline five seconds after itself, so the deadline of the sync is gone.
    @Test("closing the picker throws away the deadline the sync had set")
    func closingThePickerThrowsAwayTheDeadlineTheSyncHadSet() throws {
        let groups = try theGroups()
        var state = temporaryState(in: groups, at: 100)
        state.setPickerOpen(true, now: 101)
        state.setPickerOpen(false, now: 104)
        #expect(state.returnTimer.hasExpired(at: 105) == false)
        #expect(state.returnTimer.hasExpired(at: 109) == true)
    }

    /// Input: the picker opened at 50 on a state with `b` selected, then a `sync` at 100, read at 1000, and
    /// then closed at 200. Expected: running with the picker paused and not expired at 1000, not expired at
    /// 204.9 and expired at 205 once the picker closed. Why: the pause outlives the start, so the countdown
    /// waits for the picker to close and then runs a whole return time.
    @Test("the picker opened before the view starts waits for it to close")
    func thePickerOpenedBeforeTheViewStartsWaitsForItToClose() throws {
        let groups = try theGroups()
        var state = GroupModeState(selected: groups[1])
        state.setPickerOpen(true, now: 50)
        state.sync(main: groups[0], in: groups, policy: policy(5, .one), now: 100)
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.pauses == pauses(.picker))
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
        state.setPickerOpen(false, now: 200)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false)
        #expect(state.returnTimer.hasExpired(at: 205) == true)
    }

    /// Input: the temporary view synced at 100, fn held at 101, the picker opened at 102 and closed at 103,
    /// then fn released at 200. Expected: `.fn` alone left once the picker closed, no return at 1000, and
    /// then not expired at 204.9 and expired at 205 once fn is released. Why: every pause holds the return
    /// on its own, and closing the picker releases only the picker.
    @Test("fn and the open picker both hold, and closing the picker leaves fn holding")
    func fnAndTheOpenPickerBothHoldAndClosingThePickerLeavesFnHolding() throws {
        let groups = try theGroups()
        var state = temporaryState(in: groups, at: 100)
        state.setFnHeld(true, now: 101)
        state.setPickerOpen(true, now: 102)
        #expect(state.returnTimer.pauses == pauses(.fn, .picker))
        state.setPickerOpen(false, now: 103)
        #expect(state.returnTimer.pauses == pauses(.fn))
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
        state.setFnHeld(false, now: 200)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false)
        #expect(state.returnTimer.hasExpired(at: 205) == true)
    }

    /// Input: the temporary view synced at 100, the pointer on the bar at 101, the picker opened at 102 and
    /// closed at 103 while the pointer is still there, then the pointer leaving at 200. Expected: the
    /// pointer is the only pause left, no return at 1000, and not expired at 204.9 and expired at 205 once
    /// the pointer left. Why: the pointer and the picker each hold the return, so only the last of them
    /// ending starts the countdown again.
    @Test("the pointer on the bar and the open picker both hold")
    func thePointerOnTheBarAndTheOpenPickerBothHold() throws {
        let groups = try theGroups()
        var state = temporaryState(in: groups, at: 100)
        state.setPointerOnBar(true, now: 101)
        state.setPickerOpen(true, now: 102)
        state.setPickerOpen(false, now: 103)
        #expect(state.returnTimer.pauses == pauses(.pointer))
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
        state.setPointerOnBar(false, now: 200)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false)
        #expect(state.returnTimer.hasExpired(at: 205) == true)
    }

    /// Input: a temporary view synced at 100 and then `setPickerOpen(false, now: 50)` on it. Expected: the
    /// state is equal to the state before the call, with no pause and the deadline of the sync still there.
    /// Why: closing a picker that was never opened is nothing to do, so it must not move a countdown that
    /// is running.
    @Test("closing a picker that was never opened changes nothing")
    func closingAPickerThatWasNeverOpenedChangesNothing() throws {
        let groups = try theGroups()
        let state = temporaryState(in: groups, at: 100)
        var closed = state
        closed.setPickerOpen(false, now: 50)
        #expect(closed == state)
        #expect(closed.returnTimer.pauses.isEmpty)
        #expect(closed.returnTimer.hasExpired(at: 105) == true)
    }

    /// Input: a temporary view synced at 100, opened at 101 and opened again at 102 in one state, opened
    /// only once in the other, and both closed at 200. Expected: the two states are equal, with the picker
    /// recorded once, no return at 1000, no expiry at 204.9 and expiry at 205. Why: a pause is recorded and
    /// not counted, so opening the picker twice holds it exactly as long as opening it once.
    @Test("opening the picker twice holds it as long as opening it once")
    func openingThePickerTwiceHoldsItAsLongAsOpeningItOnce() throws {
        let groups = try theGroups()
        var once = temporaryState(in: groups, at: 100)
        once.setPickerOpen(true, now: 101)
        var twice = temporaryState(in: groups, at: 100)
        twice.setPickerOpen(true, now: 101)
        twice.setPickerOpen(true, now: 102)
        #expect(twice.returnTimer.pauses == once.returnTimer.pauses)
        #expect(twice.returnTimer.pauses == pauses(.picker))
        #expect(twice.returnTimer.hasExpired(at: 1000) == false)
        #expect(once.returnTimer.hasExpired(at: 1000) == false)
        once.setPickerOpen(false, now: 200)
        twice.setPickerOpen(false, now: 200)
        #expect(twice == once)
        #expect(twice.returnTimer.hasExpired(at: 204.9) == false)
        #expect(twice.returnTimer.hasExpired(at: 205) == true)
    }

    /// Input: the main view `a` synced at 100, the picker opened at 101 and closed at 102. Expected: `a`
    /// still selected, the timer not running and never expired. Why: the main view has nothing to return,
    /// so the picker cannot start a countdown on it.
    @Test("the picker never starts a countdown on the main view")
    func thePickerNeverStartsACountdownOnTheMainView() throws {
        let groups = try theGroups()
        var state = GroupModeState(selected: groups[0])
        state.sync(main: groups[0], in: groups, policy: policy(5, .one), now: 100)
        state.setPickerOpen(true, now: 101)
        state.setPickerOpen(false, now: 102)
        #expect(state.returnTimer.isRunning == false)
        #expect(state.selected == groups[0])
        #expect(state.returnTimer.hasExpired(at: 1000) == false)
    }

    /// Input: the picker open with fn up, and the picker open with fn held. Expected: `acceptsSwitchPress`
    /// is true in the first state and false in the second. Why: the switch press rule reads fn alone, so an
    /// open picker does not turn a press on or off.
    @Test("the open picker leaves the switch press rule to fn alone")
    func theOpenPickerLeavesTheSwitchPressRuleToFnAlone() throws {
        let groups = try theGroups()
        var fnUp = GroupModeState(selected: groups[1])
        fnUp.setPickerOpen(true, now: 10)
        #expect(fnUp.acceptsSwitchPress == true)
        #expect(fnUp.returnTimer.pauses == pauses(.picker))
        var fnHeld = GroupModeState(selected: groups[1])
        fnHeld.setFnHeld(true, now: 10)
        fnHeld.setPickerOpen(true, now: 10)
        #expect(fnHeld.acceptsSwitchPress == false)
        #expect(fnHeld.isFnHeld == true)
        #expect(fnHeld.returnTimer.pauses == pauses(.fn, .picker))
    }

    /// Input: the five pauses of `ReturnPause`, written as one set. Expected: 5, so `.picker` is a pause of
    /// its own. Why: a pause that shared a case with another would be released by that other one ending,
    /// which would let a view return while the picker is still open.
    @Test("the picker is a pause of its own")
    func thePickerIsAPauseOfItsOwn() {
        #expect(Set<ReturnPause>([.picker, .fn, .pointer, .slider, .editing]).count == 5)
    }
}
