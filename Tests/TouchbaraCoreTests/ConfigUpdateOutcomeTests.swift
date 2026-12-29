import Testing

@testable import TouchbaraCore

/// Whether a change handed to `ConfigOwner.update` reached the run. The app asks this before it acts on the
/// result: a change the run can use is one the file now holds, or one the owner keeps in memory for the run.
@Suite("Config update outcome says whether the change reached the run")
struct ConfigUpdateOutcomeTests {
    /// The six reasons a change can be held for, with a real message for each reason that carries one.
    private static let heldReasons: [ConfigHoldReason] = [
        .blocked(message: "The file is locked."),
        .fileUnusable(message: "The shape is wrong."),
        .fileHasWarnings,
        .fileChanged,
        .unreadable(message: "No permission."),
        .writeFailed(message: "No space left.")
    ]

    /// Input: the outcome `.written`. Expected: `reachedRun` true. Why: the file holds the change, so the run
    /// takes it.
    @Test("a written change reached the run")
    func writtenReachedTheRun() {
        #expect(ConfigUpdateOutcome.written.reachedRun == true)
    }

    /// Input: `.heldInMemory` of each of the six `ConfigHoldReason` cases. Expected: `reachedRun` true for
    /// all six, whatever the reason. Why: the owner keeps a held change in memory for this run, so the change
    /// is in the document and the run takes it even though the file was left alone.
    @Test("every held reason reached the run")
    func everyHeldReasonReachedTheRun() {
        for reason in Self.heldReasons {
            let outcome = ConfigUpdateOutcome.heldInMemory(reason)
            #expect(outcome.reachedRun == true, Comment(rawValue: "\(reason)"))
        }
    }

    /// Input: the outcome `.unchanged`. Expected: `reachedRun` false. Why: the document holds the change
    /// already, so no new value arrived for the run to take.
    @Test("an unchanged change did not reach the run")
    func unchangedDidNotReachTheRun() {
        #expect(ConfigUpdateOutcome.unchanged.reachedRun == false)
    }

    /// Input: the outcome `.refused` with a message of its own. Expected: `reachedRun` false. Why: the change
    /// was dropped and the document is as it was, so the run goes on with what it already had.
    @Test("a refused change did not reach the run")
    func refusedDidNotReachTheRun() {
        #expect(ConfigUpdateOutcome.refused(message: "The change would break a rule.").reachedRun == false)
    }
}
