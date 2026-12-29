import Testing

@testable import TouchbaraCore

/// What the last save of the apps list leaves under the list, and the stop it leaves for the next quit or leave. A save
/// that did not finish holds the next quit or leave to one stop. Only a save that writes the file ends that stop, so a
/// change the owner did not get written is never dropped without the user reading why first. The list itself lives in
/// the app target, which has no tests, so the rules it relies on are pinned here.
@Suite("Apps list last save and its stop")
struct AppChoicesLastSaveTests {
    /// The report of a save the owner kept in memory, as the list gets it when the file holds a value
    /// it cannot use.
    private static let heldReport = AppChoicesSaveReport(outcome: .heldInMemory(.fileHasWarnings))
    /// The report of a refused save, with the reason the owner gave.
    private static let refusedReport = AppChoicesSaveReport(
        outcome: .refused(message: "The apps list did not save."))

    /// The last save of a list whose save was held in memory: its line, and the stop it leaves.
    private static func afterHeldSave() -> AppChoicesLastSave {
        var lastSave = AppChoicesLastSave()
        lastSave.saveEnded(heldReport)
        return lastSave
    }

    /// Input: a save held in memory. Expected: the stop stands and the line is the report's line.
    /// Why: the held change has left the draft, so without a stop the next quit or leave would not ask,
    /// and the change would end with the app.
    @Test("a held save leaves its line and a stop that stands")
    func heldSaveLeavesItsLineAndAStop() {
        let lastSave = Self.afterHeldSave()
        #expect(lastSave.stopStands)
        #expect(lastSave.line != nil)
        #expect(lastSave.line == Self.heldReport.line)
    }

    /// Input: a refused save with its reason. Expected: the stop stands and the line is the reason.
    /// Why: a refused save can lose its held changes in a rebase, and then only the stop tells the next
    /// quit or leave to stop on the reason.
    @Test("a refused save leaves its reason and a stop that stands")
    func refusedSaveLeavesItsReasonAndAStop() {
        var lastSave = AppChoicesLastSave()
        lastSave.saveEnded(Self.refusedReport)
        #expect(lastSave.stopStands)
        #expect(lastSave.line == "The apps list did not save.")
    }

    /// Input: a held save, then a written save. Expected: no stop, no line, and nothing held.
    /// Why: the file now holds the change, so nothing is left for a quit or a leave to stop on.
    @Test("a written save after a held one clears the stop and the line")
    func writtenSaveClearsTheStopAndTheLine() {
        var lastSave = Self.afterHeldSave()
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .written))
        #expect(!lastSave.stopStands)
        #expect(lastSave.line == nil)
        #expect(!lastSave.holdsChanges(heldCount: 0))
    }

    /// Input: a held save, then an unchanged save, which finished without writing the file. Expected: the stop
    /// stands and the line stays. Why: nothing reached the file, so the change that was held is still only in
    /// memory, and the next quit or leave has to stop on it.
    @Test("an unchanged save does not end a standing stop, since nothing reached the file")
    func unchangedSaveDoesNotEndAStandingStop() {
        var lastSave = Self.afterHeldSave()
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .unchanged))
        #expect(lastSave.stopStands)
        #expect(lastSave.line == Self.heldReport.line)
    }

    /// Input: an unchanged save with no stop standing. Expected: no stop and no line. Why: an unchanged save that
    /// follows no held save has nothing to say, so it leaves the list as it was.
    @Test("an unchanged save with no stop standing leaves no stop and no line")
    func unchangedSaveWithNoStopLeavesNothing() {
        var lastSave = AppChoicesLastSave()
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .unchanged))
        #expect(!lastSave.stopStands)
        #expect(lastSave.line == nil)
    }

    /// Input: a held save, then a refused save, an unchanged save and a held save again, and then a written save.
    /// Expected: the stop stands after each of the saves that did not write the file, and the written save ends it
    /// with its line. Why: the stop is about the change the file does not hold, so no save that leaves the file
    /// without it can end the stop.
    @Test("only a save that writes the file ends a standing stop")
    func onlyAWrittenSaveEndsAStandingStop() {
        var lastSave = Self.afterHeldSave()
        lastSave.saveEnded(Self.refusedReport)
        #expect(lastSave.stopStands)
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .unchanged))
        #expect(lastSave.stopStands)
        lastSave.saveEnded(Self.heldReport)
        #expect(lastSave.stopStands)
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .written))
        #expect(!lastSave.stopStands)
        #expect(lastSave.line == nil)
    }

    /// Input: a refused save, then a held save. Expected: the stop stands and the line is the newer save's line.
    /// Why: each save that did not write the file sets the line from its own answer, so the words under the list
    /// always match the last save.
    @Test("a later held save replaces the line and keeps the stop")
    func laterHeldSaveReplacesTheLine() {
        var lastSave = AppChoicesLastSave()
        lastSave.saveEnded(Self.refusedReport)
        lastSave.saveEnded(Self.heldReport)
        #expect(lastSave.stopStands)
        #expect(lastSave.line == Self.heldReport.line)
    }

    /// Input: no save yet, then a held save, then a written save, with the held count at zero or one as the list
    /// reads it. Expected: a list with nothing held and no stop holds nothing, a standing stop holds something even
    /// with a count of zero, and a written save holds nothing again. Why: the quit and leave questions ask about a
    /// standing stop the way they ask about a change held in the list.
    @Test("a standing stop counts as a held change for the quit and leave questions")
    func standingStopCountsAsHeld() {
        var lastSave = AppChoicesLastSave()
        #expect(!lastSave.holdsChanges(heldCount: 0))
        #expect(lastSave.holdsChanges(heldCount: 1))
        lastSave.saveEnded(Self.heldReport)
        #expect(lastSave.holdsChanges(heldCount: 0))
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .written))
        #expect(!lastSave.holdsChanges(heldCount: 0))
    }

    /// Input: a written save, then a refused save. Expected: the stop stands again, with the refusal's line.
    /// Why: each save sets the stop from its own answer, so an earlier finished save never hides a new refusal.
    @Test("a refused save after a written one stands again")
    func refusedSaveAfterWrittenStandsAgain() {
        var lastSave = AppChoicesLastSave()
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .written))
        lastSave.saveEnded(Self.refusedReport)
        #expect(lastSave.stopStands)
        #expect(lastSave.line == "The apps list did not save.")
    }

    /// Input: no save yet. Expected: a quit or leave may go on. Why: with no stop standing, a Save answer to a quit or
    /// leave question lets it go on.
    @Test("with no stop standing, a quit or leave may go on")
    func noStopLetsTheQuitOrLeaveGoOn() {
        #expect(AppChoicesLastSave().letsQuitOrLeaveGoOn)
    }

    /// Input: a held save, then a written save. Expected: a quit or leave may not go on while the stop stands, and may
    /// once a written save ends it. Why: a held save must stop the quit or leave that asked, and only a save that
    /// writes the file lets the next one go on.
    @Test("a standing stop stops the quit or leave until a written save ends it")
    func standingStopStopsTheQuitOrLeave() {
        var lastSave = Self.afterHeldSave()
        #expect(!lastSave.letsQuitOrLeaveGoOn)
        lastSave.saveEnded(AppChoicesSaveReport(outcome: .written))
        #expect(lastSave.letsQuitOrLeaveGoOn)
    }

    /// Input: a held save, with two changes held in the list. Expected: the caption reads the count first, then the
    /// held line. Why: while a stop stands and changes are held, the user sees both, and the count does not hide the
    /// reason.
    @Test("the caption shows the count first, then the held line")
    func captionShowsTheCountThenTheLine() {
        let expected =
            "2 changes not saved. The file was not changed. The file holds a value Touchbara cannot use, "
            + "and a save would overwrite it. The new views are used until you quit."
        #expect(Self.afterHeldSave().caption(changeWords: "2 changes not saved") == expected)
    }

    /// Input: no stop, and one change held. Expected: the caption is the count alone. Why: with no stop, the caption
    /// shows only the count of held changes, as it did before a save.
    @Test("with no standing line, the caption is the count alone")
    func captionIsTheCountWithNoLine() {
        #expect(AppChoicesLastSave().caption(changeWords: "1 change not saved") == "1 change not saved")
    }

    /// Input: a held save and no change held. Expected: the caption is the held line alone. Why: a standing stop keeps
    /// its line on screen even when the list holds nothing.
    @Test("with a standing line and no count, the caption is the line alone")
    func captionIsTheLineWithNoCount() {
        let expected =
            "The file was not changed. The file holds a value Touchbara cannot use, "
            + "and a save would overwrite it. The new views are used until you quit."
        #expect(Self.afterHeldSave().caption(changeWords: nil) == expected)
    }

    /// Input: no stop and no change held. Expected: an empty caption. Why: a list with nothing to say shows no words.
    @Test("with neither a count nor a line, the caption is empty")
    func captionIsEmptyWithNeither() {
        #expect(AppChoicesLastSave().caption(changeWords: nil) == "")
    }
}
