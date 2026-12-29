import Foundation
import Testing

@testable import TouchbaraCore

/// The policy a timer runs with: `seconds` to wait, and `clicks` for what a counted press does.
private func policy(_ seconds: Int = 5, _ clicks: ReturnClicks = .one) -> ReturnPolicy {
    ReturnPolicy(seconds: seconds, clicks: clicks)
}

/// A timer that is already running with `settings`, started at `now`. Only for the tests where the start is
/// background, since a policy that never returns is not running after the start.
private func started(_ settings: ReturnPolicy, at now: TimeInterval = 100) -> ReturnTimer {
    var timer = ReturnTimer(policy: settings)
    timer.start(at: now)
    return timer
}

/// The set of pauses `reasons`, written as a literal so a test can compare the pauses of a timer with one.
private func pauses(_ reasons: ReturnPause...) -> Set<ReturnPause> {
    Set(reasons)
}

/// The auto-return clock of one temporary view. Every test gives the time it means, so the clock is a fixed
/// second on a monotonic timeline and no test waits for anything.
@Suite("The auto-return timer")
struct ReturnTimerTests {
    // Input: a new timer, read at 100 and at 1000. Expected: not running, no pauses, no countdown, and never
    // expired. Why: a view returns only once the caller starts the clock, so a timer nothing started holds
    // the view for ever.
    @Test("a new timer is not running, has no countdown and never expires")
    func aNewTimerIsNotRunningHasNoCountdownAndNeverExpires() throws {
        let timer = ReturnTimer()
        #expect(timer.policy == policy())
        #expect(timer.isRunning == false)
        #expect(timer.pauses.isEmpty)
        #expect(timer.countdown(at: 100) == nil)
        #expect(timer.hasExpired(at: 100) == false)
        #expect(timer.hasExpired(at: 1000) == false)
    }

    // Input: `start(at: 100)` on a new timer with the default policy of 5 seconds. Expected: running, not
    // expired at 104.9 and expired at 105. Why: the deadline is `now + seconds`, and the timer runs out at
    // that second.
    @Test("starting a timer puts the deadline a policy away")
    func startingATimerPutsTheDeadlineAPolicyAway() throws {
        var timer = ReturnTimer()
        timer.start(at: 100)
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 104.9) == false)
        #expect(timer.hasExpired(at: 105) == true)
    }

    // Input: `start(at: 100)` and then `start(at: 103)` on the same timer. Expected: 2 seconds left at 103,
    // expired at 105 and not at 104.9. Why: a timer that already runs keeps its deadline, so a second start
    // cannot push the return further away.
    @Test("starting a running timer keeps the first deadline")
    func startingARunningTimerKeepsTheFirstDeadline() throws {
        var timer = ReturnTimer()
        timer.start(at: 100)
        timer.start(at: 103)
        #expect(timer.countdown(at: 103)?.secondsLeft == 2)
        #expect(timer.hasExpired(at: 104.9) == false)
        #expect(timer.hasExpired(at: 105) == true)
    }

    // Input: the `.off` policy, `start(at: 100)` and a counted press at 100. Expected: not running, no
    // countdown, never expired and `.stay` from the press. Why: `.off` never returns on its own, so the timer
    // refuses to run and no press ever acts.
    @Test("with the off policy the timer never runs")
    func withTheOffPolicyTheTimerNeverRuns() throws {
        var timer = ReturnTimer(policy: policy(5, .off))
        timer.start(at: 100)
        #expect(timer.isRunning == false)
        #expect(timer.countdown(at: 100) == nil)
        #expect(timer.hasExpired(at: 1000) == false)
        let outcome = timer.press(counted: true, at: 100)
        #expect(outcome == .stay)
        #expect(timer.isRunning == false)
    }

    // Input: a counted press on a timer that was never started. Expected: `.stay`, still not running and with
    // no countdown. Why: a press acts on a running clock only, so a view the caller never timed stays until
    // it is closed.
    @Test("a press on a timer that is not running stays")
    func aPressOnATimerThatIsNotRunningStays() throws {
        var timer = ReturnTimer(policy: policy(5, .one))
        let outcome = timer.press(counted: true, at: 100)
        #expect(outcome == .stay)
        #expect(timer.isRunning == false)
        #expect(timer.countdown(at: 100) == nil)
    }

    // Input: one click policy started at 100, with a counted press at 101. Expected: `.returnToMain` and the
    // timer no longer running. Why: the press reaches the click limit, so the press itself is what sends the
    // view back and the clock has nothing left to do.
    @Test("a counted press at the one click limit returns to the main view")
    func aCountedPressAtTheOneClickLimitReturnsToTheMainView() throws {
        var timer = started(policy(5, .one))
        let outcome = timer.press(counted: true, at: 101)
        #expect(outcome == .returnToMain)
        #expect(timer.isRunning == false)
        #expect(timer.countdown(at: 101) == nil)
    }

    // Input: two click policy started at 100, with counted presses at 102 and at 106. Expected: the first
    // press is `.stay` and moves the deadline to 107, the second is `.returnToMain`. Why: the first click
    // only restarts the clock, and the timer returns when the counted clicks reach the limit.
    @Test("the first click restarts and the second of two clicks returns")
    func theFirstClickRestartsAndTheSecondOfTwoClicksReturns() throws {
        var timer = started(policy(5, .two))
        let first = timer.press(counted: true, at: 102)
        #expect(first == .stay)
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 106.9) == false)
        #expect(timer.hasExpired(at: 107) == true)
        let second = timer.press(counted: true, at: 106)
        #expect(second == .returnToMain)
        #expect(timer.isRunning == false)
    }

    // Input: the `timer` policy with counted presses at 101, 102 and 103. Expected: `.stay` three times, each
    // press moving the deadline to its own time plus 5 seconds, and the timer still running. Why: with
    // `timer` the countdown alone returns the view, so no press ever does and each one only restarts it.
    @Test("with the timer policy a counted press never returns and always restarts")
    func withTheTimerPolicyACountedPressNeverReturnsAndAlwaysRestarts() throws {
        var timer = started(policy(5, .timer))
        let first = timer.press(counted: true, at: 101)
        #expect(first == .stay)
        #expect(timer.hasExpired(at: 105.9) == false)
        #expect(timer.hasExpired(at: 106) == true)
        let second = timer.press(counted: true, at: 102)
        #expect(second == .stay)
        #expect(timer.hasExpired(at: 106.9) == false)
        #expect(timer.hasExpired(at: 107) == true)
        let third = timer.press(counted: true, at: 103)
        #expect(third == .stay)
        #expect(timer.hasExpired(at: 107.9) == false)
        #expect(timer.hasExpired(at: 108) == true)
        #expect(timer.isRunning == true)
    }

    // Input: one click policy started at 100, with an uncounted press at 101 and a counted press at 102.
    // Expected: the uncounted press is `.stay` and moves the deadline to 106, and the counted press then
    // returns. Why: the switch and the pin are not counted, so they only keep the view a little longer.
    @Test("an uncounted press restarts without counting")
    func anUncountedPressRestartsWithoutCounting() throws {
        var timer = started(policy(5, .one))
        let uncounted = timer.press(counted: false, at: 101)
        #expect(uncounted == .stay)
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 105.9) == false)
        #expect(timer.hasExpired(at: 106) == true)
        let counted = timer.press(counted: true, at: 102)
        #expect(counted == .returnToMain)
    }

    // Input: a timer started at 100 and paused with `.pointer` at 101, read at 1000. Expected: never expired,
    // and a countdown that is full, 5 seconds long and still. Why: while the pointer is on the bar the
    // countdown line holds, so the line does not move and the view does not go back.
    @Test("a paused timer never expires and its countdown is full and still")
    func aPausedTimerNeverExpiresAndItsCountdownIsFullAndStill() throws {
        var timer = started(policy(5, .one))
        timer.setPaused(.pointer, true, at: 101)
        #expect(timer.pauses == pauses(.pointer))
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 1000) == false)
        let line = try #require(timer.countdown(at: 1000))
        #expect(line.fraction == 1)
        #expect(line.secondsLeft == 5)
        #expect(line.isMoving == false)
    }

    // Input: a timer started at 100, paused with `.pointer` at 101 and unpaused at 200. Expected: no pauses,
    // running, not expired at 204.9 and expired at 205. Why: the last pause ending starts the countdown again
    // in full, so the view waits a whole policy after the pointer leaves the bar.
    @Test("the last pause ending starts the countdown again in full")
    func theLastPauseEndingStartsTheCountdownAgainInFull() throws {
        var timer = started(policy(5, .one))
        timer.setPaused(.pointer, true, at: 101)
        timer.setPaused(.pointer, false, at: 200)
        #expect(timer.pauses.isEmpty)
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 204.9) == false)
        #expect(timer.hasExpired(at: 205) == true)
    }

    // Input: a timer paused with `.pointer` at 101 and `.fn` at 102, then `.pointer` off at 200 and `.fn` off
    // at 200. Expected: `.fn` still paused after the first, and expired at 205 after the second. Why: the
    // timer stands still while any pause is set, so only the last one ending restarts it.
    @Test("ending one of two pauses leaves the timer paused")
    func endingOneOfTwoPausesLeavesTheTimerPaused() throws {
        var timer = started(policy(5, .one))
        timer.setPaused(.pointer, true, at: 101)
        timer.setPaused(.fn, true, at: 102)
        timer.setPaused(.pointer, false, at: 200)
        #expect(timer.pauses == pauses(.fn))
        #expect(timer.hasExpired(at: 1000) == false)
        timer.setPaused(.fn, false, at: 200)
        #expect(timer.hasExpired(at: 204.9) == false)
        #expect(timer.hasExpired(at: 205) == true)
    }

    // Input: `.pointer` paused at 99, `start(at: 100)` and `.pointer` off at 300. Expected: running from the
    // start, never expired while paused, and expired at 305. Why: the deadline is set once the last pause
    // ends, so a timer started under a held pointer waits a whole policy after it.
    @Test("a timer started while paused waits for the pause to end")
    func aTimerStartedWhilePausedWaitsForThePauseToEnd() throws {
        var timer = ReturnTimer()
        timer.setPaused(.pointer, true, at: 99)
        timer.start(at: 100)
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 1000) == false)
        timer.setPaused(.pointer, false, at: 300)
        #expect(timer.hasExpired(at: 304.9) == false)
        #expect(timer.hasExpired(at: 305) == true)
    }

    // Input: a timer started at 100 and paused with `.pointer`, then `stop()` and `start(at: 200)`. Expected:
    // running and still paused after the second start, no expiry until the pause ends at 300, and expired at
    // 305. Why: the pointer is still on the bar after the view went back, so a stop does not clear a pause.
    @Test("pauses survive a stop")
    func pausesSurviveAStop() throws {
        var timer = started(policy(5, .one))
        timer.setPaused(.pointer, true, at: 101)
        timer.stop()
        #expect(timer.isRunning == false)
        #expect(timer.pauses == pauses(.pointer))
        timer.start(at: 200)
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 1000) == false)
        timer.setPaused(.pointer, false, at: 300)
        #expect(timer.hasExpired(at: 304.9) == false)
        #expect(timer.hasExpired(at: 305) == true)
    }

    // Input: a two click policy started at 100, paused with `.pointer` at 101, and counted presses at 102 and
    // at 200. Expected: the first press is `.stay` with no deadline while paused, and the second is
    // `.returnToMain`. Why: a press counts whatever the pause is, and the click limit still sends the view
    // back.
    @Test("a press while paused counts and can return at the click limit")
    func aPressWhilePausedCountsAndCanReturnAtTheClickLimit() throws {
        var timer = started(policy(5, .two))
        timer.setPaused(.pointer, true, at: 101)
        let first = timer.press(counted: true, at: 102)
        #expect(first == .stay)
        #expect(timer.pauses == pauses(.pointer))
        #expect(timer.hasExpired(at: 1000) == false)
        let second = timer.press(counted: true, at: 200)
        #expect(second == .returnToMain)
        #expect(timer.isRunning == false)
    }

    // Input: one click policy, the slider touched at 101 and released at 102. Expected: `.returnToMain` from
    // the release, the timer no longer running and no pause left. Why: a slider counts once, when the finger
    // leaves it, and that release is the click that returns.
    @Test("a slider release with one click returns to the main view")
    func aSliderReleaseWithOneClickReturnsToTheMainView() throws {
        var timer = started(policy(5, .one))
        timer.setPaused(.slider, true, at: 101)
        let outcome = timer.releaseSlider(at: 102)
        #expect(outcome == .returnToMain)
        #expect(timer.isRunning == false)
        #expect(timer.pauses.isEmpty)
    }

    // Input: two click policy, the slider touched at 101, released at 150 and released again at 156.
    // Expected: the first release is `.stay` with the pause gone and the deadline at 155, the second is
    // `.returnToMain`. Why: a release ends the pause and counts as one press, so the countdown starts again
    // in full from it.
    @Test("a slider release restarts the countdown in full")
    func aSliderReleaseRestartsTheCountdownInFull() throws {
        var timer = started(policy(5, .two))
        timer.setPaused(.slider, true, at: 101)
        let first = timer.releaseSlider(at: 150)
        #expect(first == .stay)
        #expect(timer.pauses.isEmpty)
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 154.9) == false)
        #expect(timer.hasExpired(at: 155) == true)
        let second = timer.releaseSlider(at: 156)
        #expect(second == .returnToMain)
    }

    // Input: a ten second policy started at 100, read at 100, at 102.5 and at 120. Expected: a full line of
    // 10 seconds, then 0.75 of it with 7.5 seconds left and moving, then an empty line of 0 seconds. Why: the
    // line shows the share of the return time left, and it stops at zero once the timer has run out.
    @Test("the countdown counts down from a full line to an empty one")
    func theCountdownCountsDownFromAFullLineToAnEmptyOne() throws {
        var timer = ReturnTimer(policy: policy(10, .one))
        timer.start(at: 100)
        let full = try #require(timer.countdown(at: 100))
        #expect(full.fraction == 1)
        #expect(full.secondsLeft == 10)
        #expect(full.isMoving == true)
        let middle = try #require(timer.countdown(at: 102.5))
        #expect(middle.fraction == 0.75)
        #expect(middle.secondsLeft == 7.5)
        #expect(middle.isMoving == true)
        let empty = try #require(timer.countdown(at: 120))
        #expect(empty.fraction == 0)
        #expect(empty.secondsLeft == 0)
    }

    // Input: a five second policy started at 100, then `setPolicy` to ten seconds at 103. Expected: the new
    // policy stored, running, expired at 113 and not at 112.9. Why: a policy that returns restarts the
    // countdown in full, so the settings a user picks take a whole new wait to act.
    @Test("a new policy on a running timer restarts the countdown in full")
    func aNewPolicyOnARunningTimerRestartsTheCountdownInFull() throws {
        var timer = started(policy(5, .one))
        timer.setPolicy(policy(10, .one), at: 103)
        #expect(timer.policy == policy(10, .one))
        #expect(timer.isRunning == true)
        #expect(timer.hasExpired(at: 112.9) == false)
        #expect(timer.hasExpired(at: 113) == true)
    }

    // Input: a running timer given the `.off` policy at 103. Expected: the policy stored, not running, no
    // countdown and never expired. Why: a policy that never returns stops the clock at once, even in the
    // middle of a countdown.
    @Test("a policy that never returns stops a running timer")
    func aPolicyThatNeverReturnsStopsARunningTimer() throws {
        var timer = started(policy(5, .one))
        timer.setPolicy(policy(5, .off), at: 103)
        #expect(timer.policy == policy(5, .off))
        #expect(timer.isRunning == false)
        #expect(timer.countdown(at: 103) == nil)
        #expect(timer.hasExpired(at: 1000) == false)
    }

    // Input: a timer that was never started, given a thirty second `timer` policy at 100. Expected: the new
    // policy stored, still not running, no countdown and never expired. Why: with nothing running only the
    // stored policy changes, and the clock starts on the next `start`.
    @Test("a new policy on a timer that is not running is only stored")
    func aNewPolicyOnATimerThatIsNotRunningIsOnlyStored() throws {
        var timer = ReturnTimer()
        timer.setPolicy(policy(30, .timer), at: 100)
        #expect(timer.policy == policy(30, .timer))
        #expect(timer.isRunning == false)
        #expect(timer.countdown(at: 100) == nil)
        #expect(timer.hasExpired(at: 1000) == false)
    }

    // Input: a two click policy started at 100 with one counted press at 101, then `stop()`, then
    // `start(at: 200)` and a counted press at 201. Expected: not running with no countdown after the stop,
    // and `.stay` from the press after the start. Why: the stop clears the run and the counted clicks, so the
    // press after it is the first one again.
    @Test("a stop clears the run and the counted clicks")
    func aStopClearsTheRunAndTheCountedClicks() throws {
        var timer = started(policy(5, .two))
        let before = timer.press(counted: true, at: 101)
        #expect(before == .stay)
        timer.stop()
        #expect(timer.isRunning == false)
        #expect(timer.countdown(at: 102) == nil)
        #expect(timer.hasExpired(at: 102) == false)
        timer.start(at: 200)
        let after = timer.press(counted: true, at: 201)
        #expect(after == .stay)
    }
}
