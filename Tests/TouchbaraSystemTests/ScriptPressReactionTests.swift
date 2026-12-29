import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// What the bar does after a press on a script button, for each outcome the runner reports.
/// A busy press is silent. A press that starts nothing says why, unless the bar's own state already shows the reason.
@Suite("What a script press does on the bar")
struct ScriptPressReactionTests {
    /// Input: a press refused for each state except runnable. Expected: the bar redraws, and no status line is
    /// written, since the dimmed button already shows the state's tooltip.
    @Test("a refused press redraws the bar and writes no status line")
    func refusedPressRedrawsWithoutAProblem() {
        for state in ScriptState.allCases where state != .runnable {
            let effect = ScriptPressReaction.effect(for: .refused(state), title: "deploy")
            #expect(effect == ScriptPressEffect(redrawsBar: true, problem: nil), "\(state)")
        }
    }

    /// Input: a press while a run for the same button is still active. Expected: nothing changes on screen and no
    /// status line is written. Why: a busy press is silent.
    @Test("a busy press does nothing at all")
    func busyPressIsSilent() {
        let effect = ScriptPressReaction.effect(for: .alreadyRunning, title: "deploy")
        #expect(effect == ScriptPressEffect(redrawsBar: false, problem: nil))
    }

    /// Input: a press that started the script. Expected: the bar redraws to show the running line, and no status line
    /// is written. Why: the running line is the only sign that the run started.
    @Test("a started run redraws the bar for its running line")
    func startedRunRedraws() {
        let effect = ScriptPressReaction.effect(for: .started, title: "deploy")
        #expect(effect == ScriptPressEffect(redrawsBar: true, problem: nil))
    }

    /// Input: a press that opened the file in Terminal. Expected: the bar redraws, and no status line is written.
    /// Why: Terminal shows the result itself, so there is no running line and no exit report.
    @Test("a press that opened Terminal writes no status line")
    func terminalOpenWritesNoProblem() {
        let effect = ScriptPressReaction.effect(for: .openedInTerminal, title: "deploy")
        #expect(effect == ScriptPressEffect(redrawsBar: true, problem: nil))
    }

    /// Input: a press whose file could not be read for its hash. Expected: the bar redraws, and the status line says
    /// the button could not be read and did not run, with the button's title. Why: nothing else tells the user why
    /// nothing happened.
    @Test("an unreadable file says it could not be read and did not run")
    func unreadableFileSaysSo() {
        let effect = ScriptPressReaction.effect(for: .unreadable, title: "deploy")
        #expect(effect.redrawsBar)
        #expect(effect.problem == "\u{201C}deploy\u{201D} could not be read, so it did not run.")
    }

    /// Input: a press on a file with no #! line, which the system would run only through a shell. Expected: the bar
    /// redraws, and the status line says the file needs a #! line and did not run. Why: the user must learn why the
    /// file was refused, since nothing starts and no window opens.
    @Test("a file with no #! line says it needs one and did not run")
    func fileWithoutShebangSaysSo() {
        let effect = ScriptPressReaction.effect(for: .refusedWithoutShell, title: "deploy")
        #expect(effect.redrawsBar)
        #expect(effect.problem == "\u{201C}deploy\u{201D} needs a #! line at the top, so it did not run.")
    }

    /// Input: the same outcome for two buttons with different titles. Expected: each status line names its own
    /// button. Why: the words are said for the press that caused them, so they name that press's button.
    @Test("a status line names the button of its own press")
    func statusLineNamesItsButton() {
        let backup = ScriptPressReaction.effect(for: .unreadable, title: "Backup")
        #expect(backup.problem?.hasPrefix("\u{201C}Backup\u{201D}") == true)
    }

    /// Input: the Terminal fallback could not open the file of a script titled "deploy". Expected: the sentence names
    /// the title and says it could not open in Terminal and did not run. Why: a failed open must not look like a
    /// started run, and the user is told why nothing appeared.
    @Test("a Terminal that cannot open the file says so and the file did not run")
    func terminalFailureSaysSo() {
        let words = ScriptPressReaction.terminalFailure(title: "deploy")
        #expect(words == "\u{201C}deploy\u{201D} could not open in Terminal, so it did not run.")
    }
}
