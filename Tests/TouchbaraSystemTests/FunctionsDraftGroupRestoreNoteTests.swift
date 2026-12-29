import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The note a refused restore shows when another group already uses the name of the prebuilt group it would put
/// back. The note names that group, as the restore menu's tooltip does (`GroupRefusalNote.restoreText`). The other
/// refusals of a restore and the generic name note are covered by `FunctionsDraftGroupRefusalTests`.
@Suite("Functions tab draft: restore refusal note")
struct FunctionsDraftGroupRestoreNoteTests {
    /// Input: the default config loaded, the media-keys group removed, a new group renamed "media keys", then the
    /// media-keys group restored. Expected: the restore is refused and the message is exactly
    /// "A group named “Media Keys” already exists.", the restored group's own name in curly quotes.
    /// Why: the note of a restore names the group that would come back, so the user sees which group clashes,
    /// and the generic name note, which speaks of a name the user typed, does not show.
    @Test("a restore refused for a taken name names the restored group in its note")
    func aRestoreRefusedForATakenNameNamesTheRestoredGroup() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.removeGroup(GroupFixture.mediaKeys))
        let added = try #require(draft.addGroup())
        #expect(draft.renameGroup(added, to: "media keys"))
        #expect(draft.restoreGroup(GroupFixture.mediaKeys) == false)
        #expect(draft.message == "A group named “Media Keys” already exists.")
    }
}
