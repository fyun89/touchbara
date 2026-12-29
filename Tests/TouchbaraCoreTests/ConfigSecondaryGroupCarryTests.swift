import Foundation
import Testing

@testable import TouchbaraCore

/// The `bar.secondaryGroup` field on each path that carries a field of the document: the running config an Edit
/// Bar save adopts, the draft of an edit session, the change the owner holds in memory, and the rebase of an open
/// session on a write of the owner. Each path keeps the field the way it keeps `bar.mainView`.
@Suite("Config bar field secondaryGroup is carried like the other fields")
struct ConfigSecondaryGroupCarryTests {
    /// The Secondary Group the tests below set.
    private static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// The item the edit sessions below remove from the function-keys group.
    private static let removedItemID = OwnerFixtures.removedItemID

    /// The two-group document of the owner tests, with `secondary` as its Secondary Group.
    private static func document(secondary: GroupID?) -> ConfigDocument {
        var document = OwnerFixtures.baseDocument
        document.secondaryGroup = secondary
        return document
    }

    /// Input: a running config with no Secondary Group at 36 points, which adopts a saved document that names
    /// media-keys, and a running config that names media-keys, which adopts a saved document with none. Expected:
    /// the first result names media-keys and the second names none, and both keep the running height. Why: the saved
    /// file is the truth for every field Edit Bar does not edit, so the field takes the value the file holds.
    @Test("adopting takes the Secondary Group from the saved document")
    func adoptingTakesTheSecondaryGroupFromTheSavedDocument() {
        let running = ConfigDocument(barHeight: 36, groups: PrebuiltGroups.all)
        let adopted = running.adopting(Self.document(secondary: Self.mediaKeys))
        #expect(adopted.secondaryGroup == Self.mediaKeys, "the saved Secondary Group")
        #expect(adopted.barHeight == 36, "the running height")
        var named = ConfigDocument(barHeight: 36, groups: PrebuiltGroups.all)
        named.secondaryGroup = Self.mediaKeys
        let cleared = named.adopting(Self.document(secondary: nil))
        #expect(cleared.secondaryGroup == nil, "the saved none")
        #expect(cleared.barHeight == 36, "the running height")
    }

    /// Input: an edit session on a document that names media-keys, which removes an item and then resets the
    /// function-keys group. Expected: the edits are applied and the draft names media-keys after each. Why: an edit
    /// changes the groups and the unused items only, so the field passes through the draft as every other field does.
    @Test("an edit session keeps the Secondary Group through its edits")
    func anEditSessionKeepsTheSecondaryGroup() throws {
        var session = try EditFixtures.session(
            Self.document(secondary: Self.mediaKeys), width: OwnerFixtures.editWidth)
        let removed = session.remove(Self.removedItemID)
        #expect(removed == .applied, "the item was removed")
        #expect(session.resultingConfig.secondaryGroup == Self.mediaKeys, "after the removal")
        let reset = session.reset(PrebuiltGroups.functionKeys.id)
        #expect(reset == .applied, "the group was reset")
        #expect(session.resultingConfig.secondaryGroup == Self.mediaKeys, "after the reset")
    }

    /// Input: a file whose bar.returnSeconds is 3, so the owner holds its changes, and one held update that sets the
    /// Secondary Group to media-keys. Expected: the update is held in memory, and carrying the owner's held change
    /// onto a document with no Secondary Group gives media-keys. Why: a field the owner changed since the file last
    /// agreed with it is held, and a save carries it onto the draft (ConfigDocument+Held).
    @Test("a held Secondary Group change is carried onto the draft")
    func aHeldSecondaryGroupChangeIsCarriedOntoTheDraft() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.secondaryGroup = Self.mediaKeys }
        #expect(held == .heldInMemory(.fileHasWarnings), "the change stays in memory")
        let carried = owner.carryingHeld(OwnerFixtures.baseDocument)
        #expect(carried.secondaryGroup == Self.mediaKeys, "the held Secondary Group is carried")
    }

    /// Input: a warned file with one held change, to return clicks, and a document that names media-keys as its
    /// Secondary Group, a value the owner never changed since the file last agreed with it. Expected: the carry
    /// gives the held return clicks and keeps media-keys. Why: a field that differs from the owner's copy only
    /// because another hand wrote it is never held, so the hand edit stays.
    @Test("a Secondary Group another hand wrote is not carried back over")
    func aSecondaryGroupAnotherHandWroteIsNotCarriedBack() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        _ = owner.update { $0.returnClicks = .two }
        let carried = owner.carryingHeld(Self.document(secondary: Self.mediaKeys))
        #expect(carried.secondaryGroup == Self.mediaKeys, "the hand edit stays")
        #expect(carried.returnClicks == .two, "the owner's own held change is carried")
    }

    /// Input: the warned file, one held update that sets the Secondary Group to media-keys, an edit session that
    /// removes an item, and the save at Done. Expected: `.written`, the file on disk and the owner's document both
    /// name media-keys, and the hold is cleared. Why: a held Secondary Group reaches the file through the same carry
    /// as the other held fields, so a save at Done does not lose it.
    @Test("a written save keeps a held Secondary Group")
    func aWrittenSaveKeepsAHeldSecondaryGroup() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.secondaryGroup = Self.mediaKeys }
        #expect(held == .heldInMemory(.fileHasWarnings), "the change stays in memory")
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        var session = try EditFixtures.session(parsed.config, width: OwnerFixtures.editWidth)
        let removed = session.remove(Self.removedItemID)
        #expect(removed == .applied, "the item was removed")
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        #expect(reread.config.secondaryGroup == Self.mediaKeys, "the file holds the Secondary Group")
        #expect(owner.document.secondaryGroup == Self.mediaKeys, "the owner keeps it")
        #expect(owner.hold == nil, "a written save clears the hold")
    }

    /// Input: an edit session on a document with no Secondary Group that removes an item, and a write of the owner
    /// whose document names media-keys, rebased into the session. Expected: the session names media-keys in its draft
    /// and in its original, and the removed item is still off the shown group. Why: a rebase takes the file's value of
    /// every field the session does not edit, and keeps the edit the session made.
    @Test("a rebase takes the Secondary Group the write holds and keeps the session's edit")
    func aRebaseTakesTheWrittenSecondaryGroup() throws {
        var session = try EditFixtures.session(Self.document(secondary: nil), width: OwnerFixtures.editWidth)
        let removed = session.remove(Self.removedItemID)
        #expect(removed == .applied, "the item was removed")
        let entry = Data("the file when the session started".utf8)
        let event = ConfigWriteEvent(
            document: Self.document(secondary: Self.mediaKeys), data: Data("written".utf8),
            previousData: entry)
        session.rebase(onto: event, entryData: entry)
        #expect(session.resultingConfig.secondaryGroup == Self.mediaKeys, "the draft")
        #expect(session.original.secondaryGroup == Self.mediaKeys, "the original")
        let shown = session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id) ?? []
        #expect(!shown.contains { $0.id == Self.removedItemID }, "the removed item stays off the group")
    }
}
