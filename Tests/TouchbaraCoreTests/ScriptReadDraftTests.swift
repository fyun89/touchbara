import Testing

@testable import TouchbaraCore

/// The Run Script draft that Add or OK reads its file for. The read runs in the
/// background, so the sheet may change while it runs. A read approves a file and hands
/// the draft over only while the draft still holds the kind and the path it held at the
/// press, so a change of either made during the read is not applied.
@Suite("A Run Script draft held through its read")
struct ScriptReadDraftTests {
    /// A Run Script draft that has chosen `path`.
    private static func scriptDraft(_ path: String) -> ButtonDraft {
        var draft = ButtonDraft(type: .runScript)
        draft.setScriptPath(path)
        return draft
    }

    /// Input: a Run Script draft for a file, pressed and left as it was. Expected: the read
    /// holds the draft. Why: when nothing changed during the read, the file that was read is
    /// the file to approve and hand over.
    @Test("a draft left as it was at the press is still held")
    func unchangedDraftIsHeld() {
        let draft = Self.scriptDraft("/scripts/a.sh")
        #expect(ScriptReadDraft(draft: draft).isHeld(by: draft))
    }

    /// Input: a read for /scripts/a.sh, then the Type changed to Open App, or the file changed
    /// to /scripts/b.sh. Expected: the read does not hold the draft in either case. Why: the
    /// approval of a.sh must not stand for a draft the user moved away from, and an Open App
    /// draft with no app must not be handed over.
    @Test("a draft whose kind or file changed during the read is not held")
    func changedKindOrFileIsNotHeld() {
        let read = ScriptReadDraft(draft: Self.scriptDraft("/scripts/a.sh"))
        var openApp = Self.scriptDraft("/scripts/a.sh")
        openApp.setType(.openApp)
        #expect(!read.isHeld(by: openApp))
        #expect(!read.isHeld(by: Self.scriptDraft("/scripts/b.sh")))
    }

    /// Input: a read for /scripts/a.sh, then the file changed to b.sh and back to a.sh, and the
    /// kind changed to Open App and back to Run Script. Expected: the read holds the draft again
    /// once it has the kind and the file it was taken for. Why: the approval is for that kind
    /// and file, and the draft holds them again, so the press may finish.
    @Test("a draft changed back to the kind and file it was read for is held again")
    func changedBackIsHeld() {
        let read = ScriptReadDraft(draft: Self.scriptDraft("/scripts/a.sh"))
        var fileChangedBack = Self.scriptDraft("/scripts/b.sh")
        fileChangedBack.setScriptPath("/scripts/a.sh")
        #expect(read.isHeld(by: fileChangedBack))
        var kindChangedBack = Self.scriptDraft("/scripts/a.sh")
        kindChangedBack.setType(.openApp)
        kindChangedBack.setType(.runScript)
        #expect(read.isHeld(by: kindChangedBack))
    }

    /// Input: a read for /scripts/a.sh, then a title typed during the read. Expected: the read
    /// still holds the draft. Why: only the kind and the file are approved, so a title the user
    /// types meanwhile goes over with the draft.
    @Test("a title typed during the read keeps the draft held")
    func titleChangeKeepsTheDraftHeld() {
        let read = ScriptReadDraft(draft: Self.scriptDraft("/scripts/a.sh"))
        var titled = Self.scriptDraft("/scripts/a.sh")
        titled.setTitle("Deploy")
        #expect(read.isHeld(by: titled))
    }
}
