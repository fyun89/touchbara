import Testing

@testable import TouchbaraCore

/// What the apps list does with the answer of the owner after Save: whether the save finished, and the one plain
/// line it shows under the list. A quit and a leave stop on a save that did not finish, so every answer is pinned here.
@Suite("Apps list save report")
struct AppChoicesSaveReportTests {
    /// A line about a held change, built the way the list shows it: the fixed opening, the reason and the fixed ending.
    private static func heldLine(_ reason: String) -> String {
        "The file was not changed. " + reason + " The new views are used until you quit."
    }

    /// A message as the line shows it: with a full stop at the end, unless it already ends in a stop, an exclamation
    /// mark or a question mark.
    private static func withStop(_ message: String) -> String {
        let stops = [".", "!", "?"]
        return stops.contains(where: { message.hasSuffix($0) }) ? message : message + "."
    }

    /// Input: the outcome `.written`. Expected: `finished` true and `line` nil. Why: the file holds the changes, so a
    /// quit or a leave goes on and the list has nothing to say.
    @Test("a written save finishes and says nothing")
    func writtenFinishesAndIsQuiet() {
        let report = AppChoicesSaveReport(outcome: .written)
        #expect(report.finished)
        #expect(report.line == nil)
    }

    /// Input: the outcome `.unchanged`. Expected: `finished` true and `line` nil. Why: the document already holds the
    /// choices, so there is nothing left to write and nothing to say.
    @Test("an unchanged save finishes and says nothing")
    func unchangedFinishesAndIsQuiet() {
        let report = AppChoicesSaveReport(outcome: .unchanged)
        #expect(report.finished)
        #expect(report.line == nil)
    }

    /// Input: `.refused` with the message "The apps list did not save.". Expected: `finished` false and `line` is that
    /// message as it is. Why: the change was dropped, so a quit or a leave stops, and the reason the owner gave is the
    /// line the user reads.
    @Test("a refused save does not finish and shows its reason as it is")
    func refusedShowsItsReason() {
        let report = AppChoicesSaveReport(outcome: .refused(message: "The apps list did not save."))
        #expect(report.finished == false)
        #expect(report.line == "The apps list did not save.")
    }

    /// Input: `.refused` with an empty message. Expected: `finished` false and the plain line "The apps list changes
    /// could not be saved.". Why: a refusal with no words of its own still needs a line, so the user is never shown a
    /// blank.
    @Test("a refused save with no reason shows the plain line")
    func refusedWithNoReasonShowsThePlainLine() {
        let report = AppChoicesSaveReport(outcome: .refused(message: ""))
        #expect(report.finished == false)
        #expect(report.line == "The apps list changes could not be saved.")
    }

    /// Input: `.heldInMemory(.blocked)` with a message that has no full stop. Expected: `finished` false and the held
    /// line with the message and a full stop. Why: the launch flow blocked the file for the run, so the new views are
    /// kept in memory only, and the user is told the file was not changed before the app can end.
    @Test("a blocked file keeps the views in memory, does not finish, and names the reason")
    func blockedFile() {
        let report = AppChoicesSaveReport(outcome: .heldInMemory(.blocked(message: "The file is locked")))
        #expect(report.finished == false)
        #expect(report.line == Self.heldLine("The file is locked."))
    }

    /// Input: `.heldInMemory(.fileUnusable)` with the reason the app started with. Expected: `finished` false and the
    /// held line with that reason. Why: the file could not be used at startup, so nothing is read or written and the
    /// views are kept in memory only.
    @Test("an unusable file keeps the views in memory, does not finish, and names the reason")
    func unusableFile() {
        let outcome = ConfigUpdateOutcome.heldInMemory(.fileUnusable(message: "The shape is wrong"))
        let report = AppChoicesSaveReport(outcome: outcome)
        #expect(report.finished == false)
        #expect(report.line == Self.heldLine("The shape is wrong."))
    }

    /// Input: `.heldInMemory(.unreadable)` with a message of its own. Expected: `finished` false and the held line with
    /// that message. Why: the file could not be read just now, so the views stay in memory for the run and the save did
    /// not finish.
    @Test("an unreadable file keeps the views in memory, does not finish, and names the reason")
    func unreadableFile() {
        let report = AppChoicesSaveReport(outcome: .heldInMemory(.unreadable(message: "No permission")))
        #expect(report.finished == false)
        #expect(report.line == Self.heldLine("No permission."))
    }

    /// Input: `.heldInMemory(.fileHasWarnings)`. Expected: `finished` false and the held line with "The file holds a
    /// value Touchbara cannot use, and a save would overwrite it.". Why: a save would drop a hand-edited value, so the
    /// user is told what the file holds before the views are kept in memory.
    @Test(
        "a file with warnings keeps the views in memory, does not finish, and says a save would overwrite it")
    func fileHasWarnings() {
        let reason = "The file holds a value Touchbara cannot use, and a save would overwrite it."
        let report = AppChoicesSaveReport(outcome: .heldInMemory(.fileHasWarnings))
        #expect(report.finished == false)
        #expect(report.line == Self.heldLine(reason))
    }

    /// Input: `.heldInMemory(.fileChanged)`. Expected: `finished` false and the held line with "The file was changed by
    /// another program.". Why: another hand edited the file, so it is never written over and the views stay in memory.
    @Test("a file changed elsewhere keeps the views in memory, does not finish, and says so")
    func fileChanged() {
        let report = AppChoicesSaveReport(outcome: .heldInMemory(.fileChanged))
        #expect(report.finished == false)
        #expect(report.line == Self.heldLine("The file was changed by another program."))
    }

    /// Input: `.heldInMemory(.writeFailed)` with the message "No space left". Expected: `finished` false and the held
    /// line with "Could not save the apps list. " and the message, with a full stop. Why: the file is as it was, so the
    /// failed save names the apps list and the views stay in memory until the app quits.
    @Test("a failed write keeps the views in memory, does not finish, and names the apps list")
    func writeFailed() {
        let report = AppChoicesSaveReport(outcome: .heldInMemory(.writeFailed(message: "No space left")))
        #expect(report.finished == false)
        #expect(report.line == Self.heldLine("Could not save the apps list. No space left."))
    }

    /// Input: the messages "No space left", "No space left.", "No space left!" and "No space left?", for a held
    /// failed write and for a refusal. Expected: one full stop at the end of a held line and never two, and a refusal
    /// line equal to its message. Why: the lines are shown as sentences, and a message that already ends in a stop, an
    /// exclamation mark or a question mark must not gain a second full stop.
    @Test("a full stop is added to a held reason only when the message does not already end one")
    func fullStopIsAddedOnlyWhenMissing() {
        for message in ["No space left", "No space left.", "No space left!", "No space left?"] {
            let held = AppChoicesSaveReport(outcome: .heldInMemory(.writeFailed(message: message)))
            #expect(held.line == Self.heldLine("Could not save the apps list. " + Self.withStop(message)))

            let refused = AppChoicesSaveReport(outcome: .refused(message: message))
            #expect(refused.line == message)
        }
    }

    /// Input: every `ConfigUpdateOutcome` case, with all six `ConfigHoldReason` cases. Expected: no line holds an
    /// em-dash (U+2014). Why: the lines are plain sentences of the app, so no em-dash is used in any of them.
    @Test("no line of the report holds an em-dash")
    func linesHoldNoEmDash() {
        let message = "The file is locked."
        let outcomes: [ConfigUpdateOutcome] = [
            .written, .unchanged, .refused(message: message), .refused(message: ""),
            .heldInMemory(.blocked(message: message)), .heldInMemory(.fileUnusable(message: message)),
            .heldInMemory(.fileHasWarnings), .heldInMemory(.fileChanged),
            .heldInMemory(.unreadable(message: message)), .heldInMemory(.writeFailed(message: message))
        ]
        for outcome in outcomes {
            let line = AppChoicesSaveReport(outcome: outcome).line ?? ""
            #expect(line.contains("\u{2014}") == false, Comment(rawValue: line))
        }
    }
}
