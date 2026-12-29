import Foundation
import Testing

@testable import TouchbaraCore

/// What the button sheet shows and allows for one draft: when Add or OK is allowed, the one note line,
/// the copies caption, the Delete button, where focus starts and whether the sheet closes. Pure.
@Suite("Button sheet state")
struct ButtonSheetStateTests {
    private static let safari = URL(fileURLWithPath: "/Applications/Safari.app")
    private static let safariItem = BarItem(
        id: "button-safari", kind: .button(.openURL(safari)), title: "Safari", symbol: "macwindow")

    /// Input: a new draft with nothing chosen, Esc not pressed and the tab not read-only. Expected: Add not allowed, no
    /// note, no caption, no Delete button, focus on Type, and the sheet stays open. Why: a new sheet opens empty and
    /// says nothing until the user chooses something.
    @Test("a new empty draft allows no Add, shows no note and starts on Type")
    func newEmptyDraftStartsQuietly() {
        let state = ButtonSheetState.answer(
            draft: ButtonDraft(), mode: .new, appIsMissing: false, isReadOnly: false)
        #expect(!state.canConfirm)
        #expect(state.note == nil)
        #expect(state.copiesCaption == nil)
        #expect(!state.showsDelete)
        #expect(!state.startsOnTitle)
        #expect(!state.closes)
    }

    /// Input: a new Open App draft with Safari chosen and the fill-in title. Expected: Add allowed, no note.
    /// Why: a complete target with a title lets Add through.
    @Test("a complete app draft allows Add with no note")
    func completeAppDraftAllowsAdd() {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        let state = ButtonSheetState.answer(draft: draft, mode: .new, appIsMissing: false, isReadOnly: false)
        #expect(state.canConfirm)
        #expect(state.note == nil)
    }

    /// Input: Open Website with "file:///etc" typed. Expected: Add refused and the website note shown. Why: a
    /// scheme other than http or https is refused with the note.
    @Test("a refused address refuses Add and shows the website note")
    func refusedAddressShowsTheWebsiteNote() {
        var draft = ButtonDraft(type: .openWebsite)
        draft.setWebsite("file:///etc")
        let state = ButtonSheetState.answer(draft: draft, mode: .new, appIsMissing: false, isReadOnly: false)
        #expect(!state.canConfirm)
        #expect(state.note == ButtonDraft.websiteNote)
    }

    /// Input: a complete app target and a title of spaces only. Expected: Add refused with "Enter a title.".
    /// Why: a blank title is the note a complete target shows.
    @Test("a blank title with a complete target refuses Add and shows the title note")
    func blankTitleShowsTheTitleNote() {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        draft.setTitle("   ")
        let state = ButtonSheetState.answer(draft: draft, mode: .new, appIsMissing: false, isReadOnly: false)
        #expect(!state.canConfirm)
        #expect(state.note == ButtonDraft.titleNote)
    }

    /// Input: an edit of a button whose app file is gone, with the title "Safari". Expected: the moved-app note and OK
    /// refused. Why: the app is the first field, so its note is the one line the sheet shows.
    @Test("a moved app in edit mode shows its note and refuses OK")
    func movedAppShowsItsNote() throws {
        let draft = try #require(ButtonDraft(editing: Self.safariItem))
        let state = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: true, isReadOnly: false)
        #expect(!state.canConfirm)
        #expect(state.note == ButtonSheetWords.appMovedNote)
    }

    /// Input: a moved app and a blank title. Expected: the moved-app note, not the title note. Why: the target is the
    /// field above the title, so its note is the one the sheet shows (one note at a time, first by field order).
    @Test("the moved-app note comes before the title note")
    func movedAppNoteComesFirst() throws {
        var draft = try #require(ButtonDraft(editing: Self.safariItem))
        draft.setTitle("  ")
        let state = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: true, isReadOnly: false)
        #expect(state.note == ButtonSheetWords.appMovedNote)
    }

    /// Input: the moved app, then the kind changed to Open Website with a valid address. Expected: no moved-app note,
    /// and OK allowed. Why: once the kind changes, OK follows the rule of the new kind.
    @Test("changing the kind lifts the moved-app refusal")
    func changingTheKindLiftsTheRefusal() throws {
        var draft = try #require(ButtonDraft(editing: Self.safariItem))
        draft.setType(.openWebsite)
        draft.setWebsite("github.com")
        let state = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: true, isReadOnly: false)
        #expect(state.canConfirm)
        #expect(state.note == nil)
    }

    /// Input: the moved app, then another app chosen, so the app file is there again. Expected: OK allowed, no note.
    /// Why: OK stays disabled until the app is chosen again.
    @Test("choosing the app again lifts the moved-app refusal")
    func choosingTheAppAgainLiftsTheRefusal() throws {
        var draft = try #require(ButtonDraft(editing: Self.safariItem))
        draft.chooseApp(Self.safari)
        let state = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false)
        #expect(state.canConfirm)
        #expect(state.note == nil)
    }

    /// Input: an edit of a button on two groups, and on one group. Expected: the copies caption for two only, since a
    /// button on one group has no copies to name.
    @Test("the copies caption shows for an edit on two or more groups")
    func copiesCaptionFollowsTheGroupCount() throws {
        let draft = try #require(ButtonDraft(editing: Self.safariItem))
        let twoGroups = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 2), appIsMissing: false, isReadOnly: false)
        let oneGroup = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false)
        #expect(twoGroups.copiesCaption == ButtonSheetWords.copiesCaption(groups: 2))
        #expect(oneGroup.copiesCaption == nil)
    }

    /// Input: a new button, and an edit. Expected: Delete shows only for the edit, and focus starts on Title only for
    /// the edit. Why: Delete Button... is an edit-mode control and the edit opens on its title.
    @Test("Delete and the first focus follow the mode")
    func deleteAndFocusFollowTheMode() throws {
        let draft = try #require(ButtonDraft(editing: Self.safariItem))
        let edit = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false)
        let new = ButtonSheetState.answer(draft: draft, mode: .new, appIsMissing: false, isReadOnly: false)
        #expect(edit.showsDelete)
        #expect(edit.startsOnTitle)
        #expect(!new.showsDelete)
        #expect(!new.startsOnTitle)
        #expect(new.copiesCaption == nil)
    }

    /// Input: the sheet open while Edit Bar holds the file, or while the config cannot be used (read-only). Expected:
    /// the sheet must close, and the same answer without read-only keeps it open. Why: an open sheet closes
    /// unchanged when Edit Bar becomes active or the config is invalid.
    @Test("a read-only tab closes the sheet and leaves it open otherwise")
    func readOnlyClosesTheSheet() {
        let closed = ButtonSheetState.answer(
            draft: ButtonDraft(), mode: .new, appIsMissing: false, isReadOnly: true)
        let open = ButtonSheetState.answer(
            draft: ButtonDraft(), mode: .new, appIsMissing: false, isReadOnly: false)
        #expect(closed.closes)
        #expect(!open.closes)
    }

    /// Input: the kinds the Type pop-up lists in this build. Expected: Open App, Open Website, Send Shortcut and Run
    /// Script, in that order. Why: Run Script was added to the pop-up after the three kinds that came first,
    /// so a script button can be picked and edited like the others.
    @Test("the Type pop-up lists the four kinds of this build, Run Script last")
    func typePopUpListsFourKinds() {
        #expect(ButtonSheetState.kinds == [.openApp, .openWebsite, .sendShortcut, .runScript])
    }

    /// Input: a complete Send Shortcut draft in a new sheet, once while Accessibility is missing and once while it is
    /// given, and an Open App draft while it is missing. Expected: the warning shows only for Send Shortcut while
    /// Accessibility is missing, and Add stays allowed. Why: a shortcut only works once Accessibility is
    /// given, so the sheet says so under its captions, but the button can still be saved.
    @Test("the Accessibility warning shows for Send Shortcut only while Accessibility is missing")
    func accessibilityWarningShowsForShortcutsOnly() {
        var shortcut = ButtonDraft(type: .sendShortcut)
        shortcut.setShortcut(ButtonShortcut(keyCode: 35, modifiers: [.shift, .command]))
        let missing = ButtonSheetState.answer(
            draft: shortcut, mode: .new, appIsMissing: false, isReadOnly: false, accessibilityIsMissing: true)
        let given = ButtonSheetState.answer(
            draft: shortcut, mode: .new, appIsMissing: false, isReadOnly: false,
            accessibilityIsMissing: false)
        let openApp = ButtonSheetState.answer(
            draft: ButtonDraft(type: .openApp), mode: .new, appIsMissing: false, isReadOnly: false,
            accessibilityIsMissing: true)
        #expect(missing.showsAccessibilityWarning)
        #expect(missing.canConfirm)
        #expect(!given.showsAccessibilityWarning)
        #expect(!openApp.showsAccessibilityWarning)
    }

    /// Input: no kind added yet in this run. Expected: Open App.
    /// Why: the first sheet of a run opens on Open App.
    @Test("the first sheet of a run starts on Open App")
    func firstSheetStartsOnOpenApp() {
        #expect(ButtonSheetState.startingType(lastAdded: nil) == .openApp)
    }

    /// Input: the last kinds added in this run were Open Website and then Send Shortcut. Expected: the next sheet
    /// starts on the kind last added. Why: repeat builds stay on their kind.
    @Test("the next sheet starts on the kind last added in this run")
    func nextSheetRemembersTheLastKind() {
        #expect(ButtonSheetState.startingType(lastAdded: .openWebsite) == .openWebsite)
        #expect(ButtonSheetState.startingType(lastAdded: .sendShortcut) == .sendShortcut)
    }

    /// Input: each kind of this build as the last kind added, Run Script included. Expected: the next sheet starts on
    /// that same kind each time. Why: the Type pop-up lists every kind, so no sheet opens on a type it cannot
    /// show.
    @Test("the next sheet starts on the kind last added, for every kind of this build")
    func everyKindStartsTheNextSheet() {
        for type in ButtonType.allCases {
            #expect(ButtonSheetState.startingType(lastAdded: type) == type)
        }
    }

    /// Input: a new draft of each of the three kinds. Expected: Open App shows the App row, Open Website the Address
    /// row and Send Shortcut the Shortcut row, and nothing else is a target. Why: only the target row of the
    /// chosen kind shows, so the sheet never offers two targets at once.
    @Test("each kind shows its own target row")
    func eachKindShowsItsTargetRow() {
        let openApp = ButtonSheetState.answer(
            draft: ButtonDraft(type: .openApp), mode: .new, appIsMissing: false, isReadOnly: false)
        let website = ButtonSheetState.answer(
            draft: ButtonDraft(type: .openWebsite), mode: .new, appIsMissing: false, isReadOnly: false)
        let shortcut = ButtonSheetState.answer(
            draft: ButtonDraft(type: .sendShortcut), mode: .new, appIsMissing: false, isReadOnly: false)
        #expect(openApp.target == .app)
        #expect(website.target == .address)
        #expect(shortcut.target == .shortcut)
    }
}
