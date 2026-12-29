import Foundation
import Testing

@testable import TouchbaraCore

/// The `bar.fnHold` field on each path that carries a field of the document: the running config an Edit Bar save
/// adopts, the draft of an edit session, the change the owner holds in memory, the rebase of an open session on a
/// write of the owner, and the removal of the group it chooses. Each path keeps the field the way it keeps
/// `bar.secondaryGroup`, and a removal of the chosen group sends the choice back to Function Keys.
@Suite("Config bar field fnHold is carried and dropped like the other fields")
struct ConfigFnHoldCarryTests {
    /// The group the tests below choose.
    private static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// Function Keys, the default choice and the group the second test removes.
    private static let functionKeys = PrebuiltGroups.functionKeys.id

    /// The item the edit sessions below remove from the function-keys group.
    private static let removedItemID = OwnerFixtures.removedItemID

    /// The two-group document of the owner tests, with `choice` as its fn hold.
    private static func document(fnHold choice: FnHoldChoice) -> ConfigDocument {
        var document = OwnerFixtures.baseDocument
        document.fnHold = choice
        return document
    }

    /// Input: a running config with the default fn hold at 36 points, which adopts a saved document that chooses
    /// media-keys, and a running config that chooses media-keys, which adopts a saved document that chooses the next
    /// group. Expected: the first result chooses media-keys and the second the next group, and both keep the running
    /// height. Why: the saved file is the truth for every field Edit Bar does not edit, so the field takes the
    /// value the file holds.
    @Test("adopting takes the fn hold from the saved document")
    func adoptingTakesTheFnHoldFromTheSavedDocument() {
        let running = ConfigDocument(barHeight: 36, groups: PrebuiltGroups.all)
        let adopted = running.adopting(Self.document(fnHold: .group(Self.mediaKeys)))
        #expect(adopted.fnHold == .group(Self.mediaKeys), "the saved choice")
        #expect(adopted.barHeight == 36, "the running height")
        var chosen = ConfigDocument(barHeight: 36, groups: PrebuiltGroups.all)
        chosen.fnHold = .group(Self.mediaKeys)
        let reverted = chosen.adopting(Self.document(fnHold: .nextGroup))
        #expect(reverted.fnHold == .nextGroup, "the saved next group")
        #expect(reverted.barHeight == 36, "the running height")
    }

    /// Input: an edit session on a document that chooses the next group, which removes an item and then resets the
    /// function-keys group. Expected: the edits are applied and the draft chooses the next group after each. Why: an
    /// edit changes the groups and the unused items only, so the field passes through the draft as every other field.
    @Test("an edit session keeps the fn hold through its edits")
    func anEditSessionKeepsTheFnHold() throws {
        var session = try EditFixtures.session(
            Self.document(fnHold: .nextGroup), width: OwnerFixtures.editWidth)
        let removed = session.remove(Self.removedItemID)
        #expect(removed == .applied, "the item was removed")
        #expect(session.resultingConfig.fnHold == .nextGroup, "after the removal")
        let reset = session.reset(Self.functionKeys)
        #expect(reset == .applied, "the group was reset")
        #expect(session.resultingConfig.fnHold == .nextGroup, "after the reset")
    }

    /// Input: a file whose bar.returnSeconds is 3, so the owner holds its changes, and one held update that chooses
    /// the next group. Expected: the update is held in memory, and carrying the held change onto a document that
    /// chooses Function Keys gives the next group. Why: a field the owner changed since the file last agreed with it is
    /// held, and a save carries it onto the draft (ConfigDocument+Held).
    @Test("a held fn hold change is carried onto the draft")
    func aHeldFnHoldChangeIsCarriedOntoTheDraft() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.fnHold = .nextGroup }
        #expect(held == .heldInMemory(.fileHasWarnings), "the change stays in memory")
        let carried = owner.carryingHeld(OwnerFixtures.baseDocument)
        #expect(carried.fnHold == .nextGroup, "the held fn hold is carried")
    }

    /// Input: a warned file with one held change, to return clicks, and a document that chooses media-keys, a value
    /// the owner never changed since the file last agreed with it. Expected: the carry gives the held return clicks
    /// and keeps media-keys. Why: a field that differs from the owner's copy only because another hand wrote it is
    /// never held, so the hand edit stays.
    @Test("an fn hold another hand wrote is not carried back over")
    func anFnHoldAnotherHandWroteIsNotCarriedBack() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        _ = owner.update { $0.returnClicks = .two }
        let carried = owner.carryingHeld(Self.document(fnHold: .group(Self.mediaKeys)))
        #expect(carried.fnHold == .group(Self.mediaKeys), "the hand edit stays")
        #expect(carried.returnClicks == .two, "the owner's own held change is carried")
    }

    /// Input: the warned file, one held update that chooses the next group, an edit session that removes an item,
    /// and the save at Done. Expected: `.written`, the file on disk and the owner's document both choose the next
    /// group, and the hold is cleared. Why: a held fn hold reaches the file through the same carry as the other
    /// held fields, so a save at Done does not lose it.
    @Test("a written save keeps a held fn hold")
    func aWrittenSaveKeepsAHeldFnHold() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.fnHold = .nextGroup }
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
        #expect(reread.config.fnHold == .nextGroup, "the file holds the fn hold")
        #expect(owner.document.fnHold == .nextGroup, "the owner keeps it")
        #expect(owner.hold == nil, "a written save clears the hold")
    }

    /// Input: an edit session on a document with the default fn hold that removes an item, and a write of the owner
    /// whose document chooses the next group, rebased into the session. Expected: the session chooses the next group in
    /// its draft and in its original, and the removed item is still off the shown group. Why: a rebase takes the file's
    /// value of every field the session does not edit, and keeps the edit the session made.
    @Test("a rebase takes the fn hold the write holds and keeps the session's edit")
    func aRebaseTakesTheWrittenFnHold() throws {
        var session = try EditFixtures.session(
            Self.document(fnHold: ConfigDocument.defaultFnHold), width: OwnerFixtures.editWidth)
        let removed = session.remove(Self.removedItemID)
        #expect(removed == .applied, "the item was removed")
        let entry = Data("the file when the session started".utf8)
        let event = ConfigWriteEvent(
            document: Self.document(fnHold: .nextGroup), data: Data("written".utf8), previousData: entry)
        session.rebase(onto: event, entryData: entry)
        #expect(session.resultingConfig.fnHold == .nextGroup, "the draft")
        #expect(session.original.fnHold == .nextGroup, "the original")
        let shown = session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id) ?? []
        #expect(!shown.contains { $0.id == Self.removedItemID }, "the removed item stays off the group")
    }

    /// Input: a session on a document that chooses media-keys, which removes media-keys. Expected: the removal is
    /// applied and the draft chooses Function Keys, the default. Why: a chosen group the config removes is no group of
    /// the config afterwards, so the choice goes back to the default, as a main view that names it is dropped.
    @Test("removing the chosen group in a session resets the choice to Function Keys")
    func removingTheChosenGroupResetsTheChoice() throws {
        var session = try EditFixtures.session(
            Self.document(fnHold: .group(Self.mediaKeys)), width: OwnerFixtures.editWidth)
        let outcome = session.removeGroup(Self.mediaKeys)
        #expect(outcome == .applied, "the group was removed")
        #expect(session.resultingConfig.fnHold == ConfigDocument.defaultFnHold, "the draft")
    }

    /// Input: a document that chooses media-keys, dropped for the ids [media-keys], then for the ids [function-keys].
    /// Expected: the first drop gives the default choice, and the second leaves media-keys in place. Why: the drop
    /// of a removal takes away only the choice of a group the removal took, as it does for a Secondary Group.
    @Test("dropping the chosen group's id resets the choice, and any other id keeps it")
    func droppingTheChosenIdResetsTheChoice() {
        var dropped = Self.document(fnHold: .group(Self.mediaKeys))
        dropped.dropViewReferences(to: [Self.mediaKeys])
        #expect(dropped.fnHold == ConfigDocument.defaultFnHold, "the chosen group")
        var kept = Self.document(fnHold: .group(Self.mediaKeys))
        kept.dropViewReferences(to: [Self.functionKeys])
        #expect(kept.fnHold == .group(Self.mediaKeys), "another group")
    }

    /// Input: a session on a document that chooses media-keys, which removes function-keys, the other group. Expected:
    /// the removal is applied and the draft still chooses media-keys. Why: a removal drops only the views that name the
    /// removed group, and a choice of a group the config keeps stays.
    @Test("removing another group keeps the chosen group")
    func removingAnotherGroupKeepsTheChoice() throws {
        var session = try EditFixtures.session(
            Self.document(fnHold: .group(Self.mediaKeys)), width: OwnerFixtures.editWidth)
        let outcome = session.removeGroup(Self.functionKeys)
        #expect(outcome == .applied, "the group was removed")
        #expect(session.resultingConfig.fnHold == .group(Self.mediaKeys), "the draft")
    }

    /// Input: a session on the default document, which removes Function Keys while media-keys stays. Expected: the
    /// removal is applied, the draft keeps the default choice, and the choice the bar reads is the next group, since
    /// neither the chosen group nor Function Keys is left. Why: the default is the id a removed group leaves, and the
    /// fallback runs where the bar reads the choice, so the file needs no second reset.
    @Test("removing Function Keys keeps the default, and the run-time fallback is the next group")
    func removingFunctionKeysKeepsTheDefault() throws {
        var session = try EditFixtures.session(OwnerFixtures.baseDocument, width: OwnerFixtures.editWidth)
        let outcome = session.removeGroup(Self.functionKeys)
        #expect(outcome == .applied, "the group was removed")
        #expect(session.resultingConfig.fnHold == ConfigDocument.defaultFnHold, "the draft keeps the default")
        let ids = session.resultingConfig.groups.map(\.id)
        #expect(FnHoldChoice.effective(session.resultingConfig.fnHold, in: ids) == .nextGroup, "the fallback")
    }
}
