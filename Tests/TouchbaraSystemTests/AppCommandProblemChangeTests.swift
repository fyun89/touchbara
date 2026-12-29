import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("What an app command press does to the status menu's problem line")
struct AppCommandProblemChangeTests {
    @Test("an ignored press leaves the problem line as it was")
    func ignoredPressIsUnchanged() {
        // Input: the outcome ignored, for Herdr.
        // Expected: unchanged.
        // Why: an ignored press did nothing, so the line keeps what it showed.
        #expect(AppCommandOutcome.ignored.problemChange(app: "Herdr") == .unchanged)
    }

    @Test("a run that succeeded clears the problem line")
    func succeededClearsTheLine() {
        // Input: the outcome succeeded, for Herdr.
        // Expected: cleared.
        // Why: a command that ran is no longer a failure, so the menu must not keep the old line.
        #expect(AppCommandOutcome.succeeded.problemChange(app: "Herdr") == .cleared)
    }

    @Test("a run the runner refused for its tool shows the failure line")
    func toolNotVerifiedShowsFailure() {
        // Input: the outcome refused with toolNotVerified, for Herdr.
        // Expected: failed with "Herdr command failed".
        // Why: the user learns that the command did not run, and the tool's own output is not shown.
        let outcome = AppCommandOutcome.refused(.toolNotVerified)
        #expect(outcome.problemChange(app: "Herdr") == .failed("Herdr command failed"))
    }

    @Test("a run the runner refused for its key shows the failure line")
    func keyNotACommandShowsFailure() {
        // Input: the outcome refused with keyNotACommand, for Herdr.
        // Expected: failed with "Herdr command failed".
        // Why: a key that names no command still ends in the same line.
        let outcome = AppCommandOutcome.refused(.keyNotACommand)
        #expect(outcome.problemChange(app: "Herdr") == .failed("Herdr command failed"))
    }

    @Test("a run that exits with a status shows the failure line")
    func exitStatusShowsFailure() {
        // Input: the outcome failed with exit status 2, for Herdr.
        // Expected: failed with "Herdr command failed".
        // Why: a tool that exits with a failure status is a failed run.
        let outcome = AppCommandOutcome.failed(exitStatus: 2)
        #expect(outcome.problemChange(app: "Herdr") == .failed("Herdr command failed"))
    }

    @Test("a run that could not start or passed its time limit shows the failure line")
    func noExitStatusShowsFailure() {
        // Input: the outcome failed with no exit status, for Herdr.
        // Expected: failed with "Herdr command failed".
        // Why: a run that never reported a status still reads as a failure.
        let outcome = AppCommandOutcome.failed(exitStatus: nil)
        #expect(outcome.problemChange(app: "Herdr") == .failed("Herdr command failed"))
    }

    @Test("an unchanged press keeps the line that was showing")
    func unchangedKeepsTheLine() {
        // Input: the change unchanged, applied to the line "Herdr command failed", and to no line.
        // Expected: the same line in each case.
        // Why: a press that did nothing must not clear a failure the user has not seen cleared.
        #expect(
            AppCommandProblemChange.unchanged.problem(after: "Herdr command failed") == "Herdr command failed"
        )
        #expect(AppCommandProblemChange.unchanged.problem(after: nil) == nil)
    }

    @Test("a cleared change removes the line")
    func clearedRemovesTheLine() {
        // Input: the change cleared, applied to the line "Herdr command failed".
        // Expected: no line.
        // Why: a run that succeeded takes the failure off the menu.
        #expect(AppCommandProblemChange.cleared.problem(after: "Herdr command failed") == nil)
    }

    @Test("a failed change shows its text in place of any line")
    func failedShowsItsText() {
        // Input: the change failed with "Herdr command failed", applied to no line.
        // Expected: "Herdr command failed".
        // Why: the failure line is what the status menu shows.
        #expect(
            AppCommandProblemChange.failed("Herdr command failed").problem(after: nil)
                == "Herdr command failed")
    }
}
