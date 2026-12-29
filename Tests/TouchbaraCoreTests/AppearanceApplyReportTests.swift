import Testing

@testable import TouchbaraCore

/// What the Appearance tab does with the answer of `ConfigOwner.update` after Apply: whether the bar takes the
/// new look, and the one plain line it shows under the buttons.
@Suite("Appearance apply report")
struct AppearanceApplyReportTests {
    /// A line about a held change, built the way the tab shows it: the fixed opening, the reason and the fixed
    /// ending.
    private static func heldLine(_ reason: String) -> String {
        "The file was not changed. " + reason + " The new look is used until you quit."
    }

    /// A message as the report shows it: with a full stop at the end, unless it already ends in a stop, an
    /// exclamation mark or a question mark.
    private static func withStop(_ message: String) -> String {
        let stops = [".", "!", "?"]
        return stops.contains(where: { message.hasSuffix($0) }) ? message : message + "."
    }

    /// Checks that one report line holds no em-dash (U+2014).
    private func expectNoEmDash(_ report: AppearanceApplyReport) {
        if let line = report.line {
            #expect(line.contains("\u{2014}") == false, Comment(rawValue: line))
        }
    }

    /// Checks that a held outcome still applies the look and has a line to show.
    private func expectHeldApplies(_ outcome: ConfigUpdateOutcome) {
        let report = AppearanceApplyReport(outcome: outcome)
        #expect(report.looksApplied)
        #expect(report.line != nil)
    }

    /// Input: the outcome `.written`. Expected: `looksApplied` true and `line` nil. Why: the file holds the
    /// look, so the bar takes it and there is nothing else to say.
    @Test("a written change is applied and says nothing")
    func writtenIsAppliedAndQuiet() {
        let report = AppearanceApplyReport(outcome: .written)
        #expect(report.looksApplied)
        #expect(report.line == nil)
    }

    /// Input: the outcome `.unchanged`. Expected: `looksApplied` true and `line` nil. Why: the document holds
    /// the look already, so the bar takes it and there is nothing to report.
    @Test("an unchanged change is applied and says nothing")
    func unchangedIsAppliedAndQuiet() {
        let report = AppearanceApplyReport(outcome: .unchanged)
        #expect(report.looksApplied)
        #expect(report.line == nil)
    }

    /// Input: `.heldInMemory(.blocked)` with a message that has no full stop. Expected: `looksApplied` true and
    /// the held line with the message and a full stop after it. Why: the launch flow blocked the file for the
    /// run, so the look stays in memory and the user is told the file was left alone.
    @Test("a blocked file keeps the look in memory and names the reason")
    func blockedFile() {
        let report = AppearanceApplyReport(outcome: .heldInMemory(.blocked(message: "The file is locked")))
        #expect(report.looksApplied)
        #expect(report.line == Self.heldLine("The file is locked."))
    }

    /// Input: `.heldInMemory(.fileUnusable)` with the reason the app started with. Expected: `looksApplied`
    /// true and the held line with that reason. Why: the file could not be used at startup, so nothing is read
    /// or written and the look is kept in memory.
    @Test("an unusable file keeps the look in memory and names the reason")
    func unusableFile() {
        let reason = "The shape is wrong"
        let report = AppearanceApplyReport(outcome: .heldInMemory(.fileUnusable(message: reason)))
        #expect(report.looksApplied)
        #expect(report.line == Self.heldLine("The shape is wrong."))
    }

    /// Input: `.heldInMemory(.unreadable)` with a message of its own. Expected: the held line with that message.
    /// Why: the file could not be read just now, so the look stays in memory for the run.
    @Test("an unreadable file keeps the look in memory and names the reason")
    func unreadableFile() {
        let report = AppearanceApplyReport(outcome: .heldInMemory(.unreadable(message: "No permission")))
        #expect(report.looksApplied)
        #expect(report.line == Self.heldLine("No permission."))
    }

    /// Input: `.heldInMemory(.fileHasWarnings)`. Expected: the held line with "The file holds a value Touchbara
    /// cannot use, and a save would overwrite it.". Why: a save would drop a hand-edited value or a key inside a
    /// group, so the user is told what the file holds before the look is kept in memory.
    @Test("a file with warnings keeps the look in memory and says a save would overwrite it")
    func fileHasWarnings() {
        let report = AppearanceApplyReport(outcome: .heldInMemory(.fileHasWarnings))
        let reason = "The file holds a value Touchbara cannot use, and a save would overwrite it."
        #expect(report.looksApplied)
        #expect(report.line == Self.heldLine(reason))
    }

    /// Input: `.heldInMemory(.fileChanged)`. Expected: the held line with "The file was changed by another
    /// program.". Why: another hand edited the file, so it is never written over and the look stays in memory.
    @Test("a file changed elsewhere keeps the look in memory and says so")
    func fileChanged() {
        let report = AppearanceApplyReport(outcome: .heldInMemory(.fileChanged))
        #expect(report.looksApplied)
        #expect(report.line == Self.heldLine("The file was changed by another program."))
    }

    /// Input: `.heldInMemory(.writeFailed)` with a message and no full stop. Expected: the held line with "Could
    /// not save the appearance. " and the message. Why: the file is as it was, so the failed save is named and
    /// the look is still used until the app quits.
    @Test("a failed write keeps the look in memory and says the save failed")
    func writeFailed() {
        let report = AppearanceApplyReport(outcome: .heldInMemory(.writeFailed(message: "No space left")))
        #expect(report.looksApplied)
        #expect(report.line == Self.heldLine("Could not save the appearance. No space left."))
    }

    /// Input: `.refused` with a message and no full stop. Expected: `looksApplied` false and the line "Could not
    /// save the appearance. " and the message. Why: the change was dropped and the document is as it was, so the
    /// bar keeps its old look and the plain reason is shown.
    @Test("a refused change is not applied and its reason is shown")
    func refusedIsNotApplied() {
        let report = AppearanceApplyReport(outcome: .refused(message: "The look would break a rule"))
        #expect(report.looksApplied == false)
        #expect(report.line == "Could not save the appearance. The look would break a rule.")
    }

    /// Input: the messages "No space left", "No space left.", "No space left!" and "No space left?", for
    /// `.refused`, `.blocked` and `.writeFailed`. Expected: one full stop at the end of the message in every
    /// line and never two. Why: the lines are shown as sentences, and a message that already ends in a stop, an
    /// exclamation mark or a question mark must not gain a second full stop.
    @Test("a full stop is added only when the message does not already end one")
    func fullStopIsAddedOnlyWhenMissing() {
        for message in ["No space left", "No space left.", "No space left!", "No space left?"] {
            let stop = Self.withStop(message)
            let refused = AppearanceApplyReport(outcome: .refused(message: message))
            #expect(refused.line == "Could not save the appearance. " + stop)

            let blocked = AppearanceApplyReport(outcome: .heldInMemory(.blocked(message: message)))
            #expect(blocked.line == Self.heldLine(stop))

            let write = AppearanceApplyReport(outcome: .heldInMemory(.writeFailed(message: message)))
            #expect(write.line == Self.heldLine("Could not save the appearance. " + stop))
        }
    }

    /// Input: every `ConfigUpdateOutcome` case, with all six `ConfigHoldReason` cases. Expected: no line holds an
    /// em-dash (U+2014). Why: the lines are plain sentences of the app, so no em-dash is used anywhere.
    @Test("no line of the report holds an em-dash")
    func linesHoldNoEmDash() {
        let message = "The file is locked."
        expectNoEmDash(AppearanceApplyReport(outcome: .unchanged))
        expectNoEmDash(AppearanceApplyReport(outcome: .written))
        expectNoEmDash(AppearanceApplyReport(outcome: .refused(message: message)))
        expectNoEmDash(AppearanceApplyReport(outcome: .heldInMemory(.blocked(message: message))))
        expectNoEmDash(AppearanceApplyReport(outcome: .heldInMemory(.fileUnusable(message: message))))
        expectNoEmDash(AppearanceApplyReport(outcome: .heldInMemory(.fileHasWarnings)))
        expectNoEmDash(AppearanceApplyReport(outcome: .heldInMemory(.fileChanged)))
        expectNoEmDash(AppearanceApplyReport(outcome: .heldInMemory(.unreadable(message: message))))
        expectNoEmDash(AppearanceApplyReport(outcome: .heldInMemory(.writeFailed(message: message))))
    }

    /// Input: a held change of every reason. Expected: the bar takes the new look and a line is shown for each.
    /// Why: the owner keeps a held change in memory and writes it with the next successful save, so the look is
    /// used in the meantime and the user has to be told the file was not changed.
    @Test("every held reason still applies the look")
    func everyHeldReasonAppliesTheLook() {
        let message = "The file is locked."
        expectHeldApplies(.heldInMemory(.blocked(message: message)))
        expectHeldApplies(.heldInMemory(.fileUnusable(message: message)))
        expectHeldApplies(.heldInMemory(.fileHasWarnings))
        expectHeldApplies(.heldInMemory(.fileChanged))
        expectHeldApplies(.heldInMemory(.unreadable(message: message)))
        expectHeldApplies(.heldInMemory(.writeFailed(message: message)))
    }
}
