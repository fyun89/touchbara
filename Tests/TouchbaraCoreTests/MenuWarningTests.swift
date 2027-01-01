import Testing

@testable import TouchbaraCore

/// The warning mark in front of the status menu rows that need the user's attention: the two missing permissions
/// and an available update. The mark lives in one place, so every such row shows the same sign and the same space.
@Suite("Menu warning mark")
struct MenuWarningTests {
    /// Input: the update row's title, "Update Available…". Expected: the warning sign in its text form (U+26A0 then
    /// U+FE0E, so the menu draws it in the text colour and not as a coloured emoji), one space, then the title as
    /// given. Why: the menu shows this exact string, so a changed sign or space is a changed interface.
    @Test("the mark is the text-form warning sign and one space, in front of the title")
    func marksTheTitleWithTheTextWarningSign() {
        #expect(MenuWarning.marked("Update Available…") == "\u{26A0}\u{FE0E} Update Available…")
    }

    /// Input: both permissions missing, so the status problem entries hold the two permission rows. Expected: their
    /// titles behind the mark, in the menu's order: Accessibility, then Screen Recording. Why: these are the words the
    /// menu shows for the permission rows, so a changed word or a changed order fails here.
    @Test("the two permission rows read their exact titles behind the mark")
    func permissionRowsReadTheirExactTitles() {
        let entries = StatusProblemEntries.make(
            StatusProblemInput(accessibilityGranted: false, screenRecordingGranted: false))
        let titles = entries.map { MenuWarning.marked($0.text) }
        #expect(
            titles == [
                "\u{26A0}\u{FE0E} Accessibility is missing: Open Settings",
                "\u{26A0}\u{FE0E} Screen Recording is missing: Open Settings"
            ])
    }

    /// Input: an empty title. Expected: the mark and its space alone. Why: the mark is added without looking at the
    /// title, so an empty title still shows the sign rather than coming back as an empty string.
    @Test("an empty title gets the mark and its space alone")
    func emptyTitleGetsTheMarkAlone() {
        #expect(MenuWarning.marked("") == "\u{26A0}\u{FE0E} ")
    }
}
