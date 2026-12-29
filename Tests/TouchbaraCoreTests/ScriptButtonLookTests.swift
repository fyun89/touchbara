import Testing

@testable import TouchbaraCore

/// What a script button draws on the bar: enabled only while its script may run, the tooltip of the state
/// it is in, and the running line while a run is active. Pure, so the bar asks one rule for each button.
@Suite("Script button look on the bar")
struct ScriptButtonLookTests {
    /// Input: a runnable script, this account's settings readable, no run active. Expected: enabled, no tooltip and
    /// no running line. Why: a script that may run draws like any other button and shows no reason.
    @Test("a runnable script is enabled with no tooltip and no running line")
    func runnableScriptIsEnabled() {
        let look = ScriptButtonLook.make(state: .runnable, environmentIsReady: true, isRunning: false)
        #expect(look == ScriptButtonLook(isEnabled: true, tooltip: nil, showsRunningLine: false))
    }

    /// Input: a runnable script with a run active for its button. Expected: still enabled, no tooltip, and the
    /// running line shown. Why: a press while the script runs is ignored silently, so the button is not
    /// dimmed for it.
    @Test("a runnable script that is running stays enabled and shows the running line")
    func runningScriptStaysEnabled() {
        let look = ScriptButtonLook.make(state: .runnable, environmentIsReady: true, isRunning: true)
        #expect(look == ScriptButtonLook(isEnabled: true, tooltip: nil, showsRunningLine: true))
    }

    /// Input: every state except runnable, with the settings readable and no run. Expected: dimmed, with the
    /// tooltip the state carries and no running line. Why: each refused state tells the user why the button
    /// does nothing.
    @Test("every refused state is dimmed and shows the tooltip of its own state")
    func everyRefusedStateIsDimmedWithItsTooltip() {
        for state in ScriptState.allCases where state != .runnable {
            let look = ScriptButtonLook.make(state: state, environmentIsReady: true, isRunning: false)
            #expect(look.isEnabled == false, "\(state) must be dimmed")
            #expect(look.tooltip == state.tooltip, "\(state) must show its own tooltip")
            #expect(look.tooltip != nil, "\(state) must say why it is dimmed")
            #expect(look.showsRunningLine == false)
        }
    }

    /// Input: the switch turned off while a run is active, so the state is off. Expected: dimmed with the off
    /// tooltip, and the running line still shown. Why: the run finishes after the switch is turned off, and only
    /// later presses are dimmed.
    @Test("a run that is still going keeps its running line when the switch turns off")
    func offWhileRunningKeepsTheLine() {
        let look = ScriptButtonLook.make(state: .off, environmentIsReady: true, isRunning: true)
        #expect(look.isEnabled == false)
        #expect(look.tooltip == ScriptState.off.tooltip)
        #expect(look.showsRunningLine == true)
    }

    /// Input: a runnable script but this account's settings cannot be read, so no environment exists. Expected:
    /// dimmed with the unavailable tooltip. Why: without an environment no script may start, and the button says
    /// so (fail closed).
    @Test("without an environment a runnable script is dimmed and says why")
    func missingEnvironmentDimsRunnableScript() {
        let look = ScriptButtonLook.make(state: .runnable, environmentIsReady: false, isRunning: false)
        let expected = ScriptButtonLook(
            isEnabled: false, tooltip: ScriptButtonLook.unavailableTooltip, showsRunningLine: false)
        #expect(look == expected)
    }

    /// Input: a script that is not approved, with no environment. Expected: the unavailable tooltip replaces the
    /// state's own tooltip. Why: the missing environment is the first reason a press cannot run, so it is shown.
    @Test("without an environment the unavailable tooltip replaces the state's tooltip")
    func missingEnvironmentReplacesTheStateTooltip() {
        let look = ScriptButtonLook.make(state: .notApproved, environmentIsReady: false, isRunning: false)
        #expect(look.tooltip == ScriptButtonLook.unavailableTooltip)
        #expect(look.isEnabled == false)
    }

    /// Input: the running countdown that the bar draws for a run. Expected: a full line that does not move. Why: a
    /// run has no time left to count, so the line stays whole until the run ends (the countdown line's paused form).
    @Test("the running line is a full line that does not move")
    func runningLineIsFullAndStill() {
        #expect(ScriptButtonLook.runningCountdown.fraction == 1)
        #expect(ScriptButtonLook.runningCountdown.isMoving == false)
    }

    /// Input: a run held, with the return countdown of the bar at 3 seconds left. Expected: the full running line, not
    /// the return countdown. Why: a run shows its line while it is held, and a rebuild of the bar during the run must
    /// draw that line rather than the countdown of the return timer.
    @Test("a held run draws the full running line over the return countdown")
    func heldRunDrawsRunningLineOverReturnCountdown() {
        let countdown = ReturnCountdown(fraction: 0.5, secondsLeft: 3, isMoving: true)
        let running = ScriptButtonLook.runningCountdown
        #expect(ScriptButtonLook.countdownLine(runHeld: true, returnCountdown: countdown) == running)
        #expect(ScriptButtonLook.countdownLine(runHeld: true, returnCountdown: nil) == running)
    }

    /// Input: no run held, with the return countdown at 3 seconds left, then no countdown at all. Expected: the return
    /// countdown is drawn as it is, and nothing is drawn when there is none. Why: the bar's own countdown must keep
    /// working when no script runs, and a stopped return timer must still hide the line.
    @Test("without a held run the return countdown is drawn, and none stays hidden")
    func withoutHeldRunReturnCountdownIsDrawn() {
        let countdown = ReturnCountdown(fraction: 0.5, secondsLeft: 3, isMoving: true)
        #expect(ScriptButtonLook.countdownLine(runHeld: false, returnCountdown: countdown) == countdown)
        #expect(ScriptButtonLook.countdownLine(runHeld: false, returnCountdown: nil) == nil)
    }
}
