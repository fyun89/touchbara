import AppKit
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@MainActor
@Suite("Return from the keyboard in a renamed group")
struct GroupNameEditorKeyMonitorTests {
    @Test("Return with a valid typed name is swallowed by the key monitor and commits the name once")
    func returnWithAValidNameIsSwallowedAndCommits() throws {
        // Input: the row of "work" named "Work", "Music" typed over the selected name, then a Return press (key
        // code 36) made in the row's window and handed to the key monitor's rule.
        // Expected: the rule returns nil, so the press goes no further; onCommit gets "Music" once, the edit is over.
        // Why: the window's default button, Save, takes a Return that is passed on, and a Save writes the draft.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("Music")
        let press = try keyDown(36, characters: "\r", in: row.window)
        #expect(press.window === row.window, "the press must come from the field's window")
        #expect(row.editor.handleKeyDown(press) == nil, "the monitor must swallow a Return the field takes")
        #expect(row.commits.map(\.name) == ["Music"])
        #expect(!row.editor.isEditing)
    }

    @Test("Return with a refused name is swallowed, keeps the edit open and reports its note")
    func returnWithARefusedNameIsSwallowedAndKeepsTheEdit() throws {
        // Input: the row of "work" with its name typed as empty, then a Return press made in the row's window and
        // handed to the key monitor's rule.
        // Expected: the rule returns nil, nothing is committed, the edit stays open and the name note is reported once.
        // Why: a refused Return must say why, and must not reach Save, which would end the edit with the old name.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        try row.type("")
        let press = try keyDown(36, characters: "\r", in: row.window)
        #expect(press.window === row.window, "the press must come from the field's window")
        #expect(row.editor.handleKeyDown(press) == nil, "the monitor must swallow a Return the field takes")
        #expect(row.commits.isEmpty)
        #expect(row.editor.isEditing)
        #expect(row.notes == [GroupNaming.invalidNameNote])
    }

    @Test("a letter key passes through the key monitor unchanged, so the field types it")
    func aLetterKeyPassesThroughUnchanged() throws {
        // Input: the row of "work" under rename, and the "a" key (key code 0) pressed in the row's window and handed
        // to the key monitor's rule.
        // Expected: the rule returns the same event object, the edit stays open and nothing is committed.
        // Why: the monitor takes only Return; every other key must reach the field, which types it.
        let row = RenameRow(id: try #require(GroupID("work")), name: "Work")
        row.beginRename()
        let press = try keyDown(0, characters: "a", in: row.window)
        #expect(press.window === row.window, "the press must come from the field's window")
        #expect(row.editor.handleKeyDown(press) === press, "the monitor must hand the key on unchanged")
        #expect(row.editor.isEditing)
        #expect(row.commits.isEmpty)
    }
}
