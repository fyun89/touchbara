import Testing

@testable import TouchbaraCore

/// The lines of the status menu's problem block: what each line does and the words it shows.
@Suite("The lines of the problem block")
struct StatusProblemEntriesTests {
    /// Input: everything granted and no note, no problem and no dropped item. Expected: no entries at all.
    /// Why: the menu shows no empty problem block and no empty separator when the run has nothing to
    /// report.
    @Test("an input with nothing wrong gives no entries")
    func allGoodInputGivesNoEntries() {
        let input = StatusProblemInput(accessibilityGranted: true, screenRecordingGranted: true)
        #expect(StatusProblemEntries.make(input) == [])
    }

    /// Input: everything set: both permissions missing, a note, a config problem, one missing switch
    /// target, an edit notice, two dropped items and one problem. Expected: eight entries in the order of
    /// the brief, the two permission rows clickable and the rest notes. Why: the menu shows the run's
    /// problems in one order every time, so the user finds a line where it was before.
    @Test("every part set gives eight entries in order, the permissions clickable and the rest notes")
    func everyPartGivesEntriesInOrder() {
        let input = StatusProblemInput(
            accessibilityGranted: false, screenRecordingGranted: false,
            configNote: "Config: the old settings file was replaced by the new format.",
            configProblem: "the file could not be read", missingSwitchTargets: ["goes nowhere"],
            editNotice: "three items moved", droppedItems: 2, problems: ["the bar was covered"])
        let entries = StatusProblemEntries.make(input)
        #expect(
            entries.map(\.kind) == [
                .openAccessibility, .openScreenRecording, .note, .note, .note, .note, .note, .note
            ])
        #expect(
            entries.map(\.text) == [
                "Accessibility is missing: Open Settings",
                "Screen Recording is missing: Open Settings",
                "Config: the old settings file was replaced by the new format.",
                "Config: the file could not be read",
                "Config: goes nowhere",
                "Edit: three items moved",
                "2 items do not fit on the bar",
                "Problem: the bar was covered"
            ])
    }

    /// Input: only the Accessibility permission missing. Expected: one row of kind `.openAccessibility`
    /// with its words. Why: that permission is what the bar cannot draw without, so its row opens the
    /// settings that grant it.
    @Test("a missing Accessibility permission gives one clickable row")
    func missingAccessibilityGivesOneRow() {
        let input = StatusProblemInput(accessibilityGranted: false, screenRecordingGranted: true)
        #expect(
            StatusProblemEntries.make(input) == [
                StatusProblemEntry(kind: .openAccessibility, text: "Accessibility is missing: Open Settings")
            ])
    }

    /// Input: only the Screen Recording permission missing. Expected: one row of kind
    /// `.openScreenRecording`. Why: that row opens the settings of the other permission, so the user can
    /// grant both one after the other.
    @Test("a missing Screen Recording permission gives one clickable row")
    func missingScreenRecordingGivesOneRow() {
        let input = StatusProblemInput(accessibilityGranted: true, screenRecordingGranted: false)
        #expect(
            StatusProblemEntries.make(input) == [
                StatusProblemEntry(
                    kind: .openScreenRecording, text: "Screen Recording is missing: Open Settings")
            ])
    }

    /// Input: a config note only. Expected: one note with the text as it is, with no "Config:" added in
    /// front. Why: the note already begins with "Config:", and a second start would read twice.
    @Test("a config note is shown as it is")
    func configNoteIsShownAsItIs() {
        let input = StatusProblemInput(
            accessibilityGranted: true, screenRecordingGranted: true, configNote: "Config: kept as a backup.")
        #expect(StatusProblemEntries.make(input).map(\.text) == ["Config: kept as a backup."])
    }

    /// Input: three missing switch targets. Expected: three notes, each with "Config: " in front, in their
    /// order. Why: a switch button that goes nowhere is a config problem, and the menu keeps the order of
    /// the buttons.
    @Test("three missing switch targets give three config notes in order")
    func threeMissingTargetsGiveThreeNotes() {
        let input = StatusProblemInput(
            accessibilityGranted: true, screenRecordingGranted: true,
            missingSwitchTargets: ["first", "second", "third"])
        #expect(
            StatusProblemEntries.make(input).map(\.text) == [
                "Config: first", "Config: second", "Config: third"
            ])
    }

    /// Input: a count of 0, of -1, of 1 and of 2 dropped items. Expected: nil, nil, "1 item does not fit on
    /// the bar" and "2 items do not fit on the bar". Why: nothing dropped adds no line, and the words have
    /// to read right for one item and for several.
    @Test("the dropped item text is nil at zero or less and counts in words")
    func droppedItemsTextCounts() {
        #expect(StatusProblemEntries.droppedItemsText(0) == nil)
        #expect(StatusProblemEntries.droppedItemsText(-1) == nil)
        #expect(StatusProblemEntries.droppedItemsText(1) == "1 item does not fit on the bar")
        #expect(StatusProblemEntries.droppedItemsText(2) == "2 items do not fit on the bar")
    }

    /// Input: a dropped count of 1 only. Expected: one note with the words for a single item. Why: the
    /// count of the items decides the words of the line, so one item does not read as several.
    @Test("one dropped item gives one note about one item")
    func oneDroppedItemGivesOneNote() {
        let input = StatusProblemInput(
            accessibilityGranted: true, screenRecordingGranted: true, droppedItems: 1)
        #expect(StatusProblemEntries.make(input).map(\.text) == ["1 item does not fit on the bar"])
    }
}
