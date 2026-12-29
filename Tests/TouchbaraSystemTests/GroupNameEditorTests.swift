import AppKit
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A view that takes the focus, as the list's table does in the app.
@MainActor
final class FocusSink: NSView {
    override var acceptsFirstResponder: Bool { true }
}

/// One group row under rename: a window that is never shown, the name field, a view that takes the focus after the
/// edit, and the editor with what it reports: the names it commits and the notes it shows. No system event is posted.
@MainActor
final class RenameRow {
    let id: GroupID
    let name: String
    let window: NSWindow
    let field: NSTextField
    let focusAfter = FocusSink(frame: NSRect(x: 10, y: 20, width: 80, height: 24))
    let editor = GroupNameEditor()
    /// The names the editor committed through `onCommit`, in order, each with the group it renames.
    private(set) var commits: [(id: GroupID, name: String)] = []
    /// The notes the editor reported through `onNote`, in order: a note, or nil when the note went away.
    private(set) var notes: [String?] = []

    /// The note the editor reported last, or nil when none is shown.
    var lastNote: String? { notes.last ?? nil }

    init(id: GroupID, name: String) {
        self.id = id
        self.name = name
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 120), styleMask: [.titled],
            backing: .buffered,
            defer: false)
        // A closed window stays alive, so a test can still read the row after its window has closed.
        window.isReleasedWhenClosed = false
        field = NSTextField(labelWithString: name)
        field.frame = NSRect(x: 10, y: 70, width: 300, height: 22)
        window.contentView?.addSubview(field)
        window.contentView?.addSubview(focusAfter)
        editor.onCommit = { [weak self] committedID, committedName in
            self?.commits.append((id: committedID, name: committedName))
        }
        editor.onNote = { [weak self] note in
            self?.notes.append(note)
        }
    }

    /// Opens the rename as the list does: the group is the one the list checks a commit against, and the view takes
    /// the focus when the edit ends.
    func beginRename() {
        let groups = [BarGroup(id: id, name: name, items: [])]
        editor.begin(id: id, field: field, name: name, groups: groups, focusAfter: focusAfter)
    }

    /// The field editor of the open edit: the text view that holds the typed name and takes the commands.
    func fieldEditor() throws -> NSTextView {
        try #require(field.currentEditor() as? NSTextView)
    }

    /// Types `text` over the selected name, as typing does in the field editor.
    func type(_ text: String) throws {
        let editorView = try fieldEditor()
        editorView.insertText(text, replacementRange: editorView.selectedRange())
    }

    /// Presses Return in the field editor, the command that a Return key gives the field.
    func pressReturn() throws {
        let editorView = try fieldEditor()
        editorView.doCommand(by: #selector(NSResponder.insertNewline(_:)))
    }
}

/// A key-down event for `keyCode` made in `window`, as its keyboard would make it; it is made, never posted.
@MainActor
func keyDown(_ keyCode: UInt16, characters: String, in window: NSWindow) throws -> NSEvent {
    try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode))
}

@MainActor
@Suite("Renaming a group in its row")
struct GroupNameEditorTests {
    @Test("begin opens the name for editing with the whole name selected")
    func beginOpensTheWholeNameForEditing() throws {
        // Input: the row of the group "work" showing "Work", in a window that is never shown, with the rename begun.
        // Expected: the editor is open, the field and its field editor are editable, and all of "Work" is selected.
        // Why: the first typed character then replaces the whole name, as a user who double-clicks the row expects.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        #expect(row.editor.isEditing)
        #expect(row.field.isEditable)
        let fieldEditor = try row.fieldEditor()
        #expect(fieldEditor.isEditable)
        #expect(fieldEditor.selectedRange() == NSRange(location: 0, length: row.name.utf16.count))
    }

    @Test("Return commits the typed name to onCommit and ends the edit")
    func returnCommitsTheTypedName() throws {
        // Input: the row of "work" named "Work", with "Music" typed over the selected name, then Return.
        // Expected: onCommit gets the group and "Music" once, and the edit is over.
        // Why: Return is how a user keeps a new name, and the list stores only what onCommit reports.
        let id = try #require(GroupID("work"))
        let row = RenameRow(id: id, name: "Work")
        row.beginRename()
        try row.type("Music")
        try row.pressReturn()
        #expect(row.commits.count == 1)
        #expect(row.commits.first?.id == id)
        #expect(row.commits.first?.name == "Music")
        #expect(!row.editor.isEditing)
    }

    @Test("Escape puts the old name back, ends the edit and reports no commit")
    func escapeRestoresTheOldName() throws {
        // Input: the row of "work" named "Work", with "Music" typed over the selected name, then Escape.
        // Expected: the field shows "Work" again, the edit is over, and onCommit is never called.
        // Why: Escape discards what was typed, so the list never stores a name the user took back.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        let fieldEditor = try row.fieldEditor()
        fieldEditor.insertText("Music", replacementRange: fieldEditor.selectedRange())
        fieldEditor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(row.field.stringValue == "Work")
        #expect(!row.editor.isEditing)
        #expect(row.commits.isEmpty)
    }

    // MARK: Return key path (the key monitor's rule)

    @Test("Return from the field's own window is taken while the name is edited")
    func returnFromTheFieldWindowIsTaken() throws {
        // Input: the row of "work" under rename, and a Return key press (key code 36) made in the row's window.
        // Expected: the editor takes the press, so the window's default button does not take it first.
        // Why: Return ends the typed name, and the window's Save button must not take the key before the field does.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        let press = try keyDown(36, characters: "\r", in: row.window)
        #expect(press.window === row.window, "the press must come from the field's window")
        #expect(row.editor.takesReturn(press))
    }

    @Test("keypad Enter is taken as Return while the name is edited")
    func keypadEnterIsTakenAsReturn() throws {
        // Input: the row of "work" under rename, and a keypad Enter press (key code 76) made in the row's window.
        // Expected: the editor takes the press.
        // Why: the keypad Enter key commits a name in the same way as Return, so it must not reach the window either.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        let press = try keyDown(76, characters: "\r", in: row.window)
        #expect(row.editor.takesReturn(press))
    }

    @Test("a letter key is not taken, so the field types it")
    func aLetterKeyIsNotTaken() throws {
        // Input: the row of "work" under rename, and the "a" key (key code 0) pressed in the row's window.
        // Expected: the editor does not take the press.
        // Why: only Return and keypad Enter end the edit; every other key is left to the field to type.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        let press = try keyDown(0, characters: "a", in: row.window)
        #expect(!row.editor.takesReturn(press))
    }

    @Test("Return from another window is not taken")
    func returnFromAnotherWindowIsNotTaken() throws {
        // Input: the row of "work" under rename, and a Return press made in a second window that is never shown.
        // Expected: the press belongs to that second window, and the editor does not take it.
        // Why: the editor acts only on the window of the field it edits, so another window's Return is left alone.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        let other = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled],
            backing: .buffered,
            defer: false)
        let press = try keyDown(36, characters: "\r", in: other)
        #expect(press.window === other, "the press must come from the second window")
        #expect(!row.editor.takesReturn(press))
    }

    @Test("Return is taken only while a name is being edited")
    func returnIsTakenOnlyWhileEditing() throws {
        // Input: one Return press made in the row's window before the rename begins, while it is open, and after
        // Escape has ended it.
        // Expected: not taken, then taken, then not taken again.
        // Why: an ended edit must not keep taking Return, or the key would be swallowed in other fields.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        let press = try keyDown(36, characters: "\r", in: row.window)
        #expect(press.window === row.window, "the press must come from the field's window")
        #expect(!row.editor.takesReturn(press), "no edit is open yet")
        row.beginRename()
        #expect(row.editor.takesReturn(press), "the name is being edited")
        row.editor.cancel()
        #expect(!row.editor.takesReturn(press), "the edit has ended")
    }

    @Test("Return is not taken while an input method still composes text")
    func returnIsNotTakenWhileTextIsComposed() throws {
        // Input: the row of "work" under rename, "ni" set as marked text by an input method, and a Return press;
        // then the composition is confirmed and the same press comes again.
        // Expected: the first press is not taken, so the input method keeps it; the second press is taken.
        // Why: Return in the middle of a composition confirms the composed text, and must not end the name.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        let editorView = try row.fieldEditor()
        editorView.setMarkedText(
            "ni", selectedRange: NSRange(location: 2, length: 0), replacementRange: editorView.selectedRange()
        )
        #expect(editorView.hasMarkedText())
        let press = try keyDown(36, characters: "\r", in: row.window)
        #expect(!row.editor.takesReturn(press), "the composition is still open")
        editorView.unmarkText()
        #expect(row.editor.takesReturn(press), "the composition is confirmed")
    }

    // MARK: Focus leaving the field and list commands

    @Test("leaving the field after a typed name commits the name and ends the edit")
    func leavingTheFieldCommitsTheTypedName() throws {
        // Input: the row of "work" named "Work", "Music" typed over the selected name, then the focus moved to the view
        // after the field, as a click or Tab elsewhere does.
        // Expected: the focus moves, onCommit gets "Music" once, and the edit is over.
        // Why: a name the group may take is committed during the focus change, so a Save clicked next holds it.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("Music")
        let moved = row.window.makeFirstResponder(row.focusAfter)
        #expect(moved)
        #expect(row.commits.map(\.name) == ["Music"])
        #expect(!row.editor.isEditing)
    }

    @Test("leaving the field with an empty name is refused: focus stays, edit stays open, note shows")
    func leavingTheFieldWithAnEmptyNameIsRefused() throws {
        // Input: the row of "work" under rename, its name typed as empty, then the focus moved to the view
        // after the field.
        // Expected: the focus does not move, the edit stays open, nothing is committed, and the name note is shown.
        // Why: an empty name must not reach the list, and the field must stay open so the user sees why.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("")
        let moved = row.window.makeFirstResponder(row.focusAfter)
        #expect(!moved)
        #expect(row.editor.isEditing)
        #expect(row.commits.isEmpty)
        #expect(row.lastNote == GroupNaming.invalidNameNote)
    }

    @Test("endForCommand commits a valid typed name before it returns")
    func endForCommandCommitsTheTypedName() throws {
        // Input: "Music" typed over the name of "work", then a command of the list (Add, Remove, Restore, Change Icon
        // or a drop) that calls endForCommand.
        // Expected: onCommit has "Music" when endForCommand returns, and the edit is over.
        // Why: such a command does not wait for the name, so the leave question asked after it sees the name
        // in the draft.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("Music")
        row.editor.endForCommand()
        #expect(row.commits.map(\.name) == ["Music"])
        #expect(!row.editor.isEditing)
    }

    @Test("endForCommand with an empty name puts the old name back and commits nothing")
    func endForCommandRestoresARefusedName() throws {
        // Input: the name of "work" typed as empty, then a command of the list that calls endForCommand.
        // Expected: the field shows "Work" again, the edit is over, and onCommit is never called.
        // Why: an empty name is refused, so the list keeps the name the group had.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("")
        row.editor.endForCommand()
        #expect(row.commits.isEmpty)
        #expect(!row.editor.isEditing)
        #expect(row.field.stringValue == "Work")
    }

    // MARK: Refused-name note on Return and the refreshed groups

    @Test("Return with an empty name keeps the edit open and reports the name note once")
    func returnWithAnEmptyNameReportsTheNameNote() throws {
        // Input: the row of "work" with its name typed as empty, then Return.
        // Expected: the edit stays open, nothing is committed, and the note GroupNaming.invalidNameNote is reported.
        // Why: a refused Return must say why the name was not kept, in the field's help and in the footer.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("")
        try row.pressReturn()
        #expect(row.editor.isEditing)
        #expect(row.commits.isEmpty)
        #expect(row.notes == [GroupNaming.invalidNameNote])
    }

    @Test("the refused-name note goes away once the typed name may be taken")
    func theRefusedNameNoteGoesAwayWhenTheNameIsAllowed() throws {
        // Input: the row of "work" with its name typed as empty and Return pressed, so the note shows; then
        // "Music" typed.
        // Expected: the note is reported once and then taken away, the edit is still open and nothing is committed.
        // Why: the note follows the text, so the field stops saying the name is refused once it is not.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("")
        try row.pressReturn()
        try row.type("Music")
        #expect(row.notes == [GroupNaming.invalidNameNote, nil])
        #expect(row.editor.isEditing)
        #expect(row.commits.isEmpty)
    }

    @Test("a name another group holds is refused on Return once the groups are refreshed")
    func aNameAnotherGroupHoldsIsRefusedAfterARefresh() throws {
        // Input: the row of "work" under rename; the list refreshes so that another group is named "Music";
        // then "Music" is typed and Return pressed.
        // Expected: nothing is committed, the edit stays open, and the name note is reported.
        // Why: a commit is checked against the groups the list shows now, so a name taken during the edit is
        // not stored.
        let id = try #require(GroupID("work"))
        let row = RenameRow(id: id, name: "Work")
        row.beginRename()
        let other = BarGroup(id: try #require(GroupID("other")), name: "Music", items: [])
        row.editor.refreshGroups([BarGroup(id: id, name: "Work", items: []), other])
        try row.type("Music")
        try row.pressReturn()
        #expect(row.commits.isEmpty)
        #expect(row.editor.isEditing)
        #expect(row.lastNote == GroupNaming.invalidNameNote)
    }

    @Test("a name no group holds after a refresh still commits on Return")
    func aFreeNameStillCommitsAfterARefresh() throws {
        // Input: the row of "work" under rename; the list refreshes so that another group is named "Radio";
        // then "Music" is typed and Return pressed.
        // Expected: "Music" is committed once, and the edit is over.
        // Why: a refresh replaces the groups a commit is checked against, and does not refuse every name.
        let id = try #require(GroupID("work"))
        let row = RenameRow(id: id, name: "Work")
        row.beginRename()
        let other = BarGroup(id: try #require(GroupID("other")), name: "Radio", items: [])
        row.editor.refreshGroups([BarGroup(id: id, name: "Work", items: []), other])
        try row.type("Music")
        try row.pressReturn()
        #expect(row.commits.map(\.name) == ["Music"])
        #expect(!row.editor.isEditing)
    }
}
