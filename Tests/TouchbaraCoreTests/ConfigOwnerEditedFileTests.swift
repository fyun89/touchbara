import Foundation
import Testing

@testable import TouchbaraCore

/// The Edit Bar save writes the file the session read, which the app resolved for that session, so the file
/// is not always the one the owner was made with. After a save that wrote it the owner follows that file, so
/// the later implicit writes go to the same place, and a save that wrote nothing leaves the owner where it
/// was.
@Suite("The config owner saves the file the edit session read")
struct ConfigOwnerEditedFileSaveTests {
    /// The config file the edit session of these tests read. The app resolves the config.json symlink each
    /// time Edit Bar starts, so the session can name a file the owner was not made with.
    private static let target = URL(fileURLWithPath: "/virtual/dotfiles/config.json")

    /// Where the save rule of a session on `target` puts a draft beside that file.
    private static let targetDraft = URL(fileURLWithPath: "/virtual/dotfiles/config.draft.json")

    /// The bytes another hand writes over the file the session read while the session runs.
    private static let foreign = Data("changed by another hand".utf8)

    /// A session on the shown group of `config` with one item removed, which is the edit a save below makes.
    /// The remove is on its own line, since a mutating call cannot sit inside a check.
    private func edited(_ config: ConfigDocument) throws -> EditSession {
        var session = try EditFixtures.session(config, width: OwnerFixtures.editWidth)
        let outcome = session.remove(OwnerFixtures.removedItemID)
        #expect(outcome == .applied, "the edit was applied")
        return session
    }

    /// The function-keys items a session has removed its item from.
    private func keptFunctionKeys() -> [BarItem] {
        PrebuiltGroups.functionKeys.items.filter { $0.id != OwnerFixtures.removedItemID }
    }

    /// Input: the same clean bytes at the owner's own file and at the file the session read, an owner on
    /// those bytes, an edited session, and a save that names the session's file. Expected: `.written`, the
    /// backup first and then that file, the removed item in the bytes now at it, and the owner's own file
    /// still holding the start bytes. Why: the save writes the file the edit session read, with the backup
    /// and the draft name of that file, and never the file the owner was made with.
    @Test("a save writes the file the session read")
    func aSaveWritesTheFileTheSessionRead() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes, Self.target: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "the file at the start is the one the owner read")
        let session = try edited(owner.document)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes, fileURL: Self.target)
        #expect(outcome == .written)
        #expect(files.writes.map(\.url) == [Self.target.appendingPathExtension("bak"), Self.target])
        let onDisk = try #require(files.files[Self.target])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems == keptFunctionKeys(), "the item the session removed is off the group")
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the owner's own file is left as it was")
    }

    /// Input: the same store, a session on the file at the target, another hand changes the bytes at that
    /// file after the session started, and a save whose entry bytes are the ones the session started from.
    /// Expected: `.draftWritten(.fileChanged, draft:)` with the draft beside the target file, and nothing
    /// written at the owner's own file or at the draft beside it. Why: the byte check and the draft name are
    /// those of the file the session read, so a foreign change there gives a draft beside that file alone.
    @Test("a save beside the target keeps the draft beside it")
    func aSaveBesideTheTargetKeepsTheDraftBesideIt() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes, Self.target: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let session = try edited(owner.document)
        files.files[Self.target] = Self.foreign
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes, fileURL: Self.target)
        #expect(outcome == .draftWritten(.fileChanged, draft: Self.targetDraft))
        #expect(files.writes.map(\.url) == [Self.targetDraft], "only the draft beside the target is written")
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the owner's own file is left as it was")
        #expect(files.files[OwnerFixtures.draftURL] == nil, "no draft is written beside the owner's file")
    }

    /// Input: the save of the first test, then one update. Expected: the update is `.written`, the file at
    /// the target holds `returnClicks == .two` beside the removed item, the owner's own file still holds the
    /// start bytes, and no write after the save names that file. Why: a save that wrote moves the owner on to
    /// the file it wrote and takes the bytes it wrote as its own, so the later implicit writes go there too.
    @Test("the owner follows the file a save wrote")
    func theOwnerFollowsTheFileASaveWrote() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes, Self.target: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let session = try edited(owner.document)
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes, fileURL: Self.target)
        #expect(saved == .written)
        let outcome = owner.update { $0.returnClicks = .two }
        #expect(outcome == .written, "the file the save wrote is the file the owner writes now")
        #expect(files.writes.count == 3, "the backup, the save and the update")
        #expect(files.writes.last?.url == Self.target, "the update goes to the file the save wrote")
        #expect(!files.writes.contains { $0.url == OwnerFixtures.fileURL }, "no write names the old file")
        let onDisk = try #require(files.files[Self.target])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems == keptFunctionKeys(), "the item the session removed stays off the group")
        #expect(reread.config.returnClicks == .two, "the update after the save is written")
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the owner's own file is left as it was")
    }

    /// Input: an owner as in the first test, a save at the target whose bytes another hand changed, so the
    /// draft goes beside that file, and then one update. Expected: `.draftWritten(.fileChanged, draft:)`,
    /// then the update is `.written` and it wrote the owner's own file, not the target, which is still the
    /// foreign bytes. Why: a save that wrote nothing leaves the owner on its own file, so the run keeps
    /// writing the file it started on.
    @Test("a save that wrote nothing leaves the owner on its file")
    func aSaveThatWroteNothingLeavesTheOwnerOnItsFile() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes, Self.target: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let session = try edited(owner.document)
        files.files[Self.target] = Self.foreign
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes, fileURL: Self.target)
        #expect(saved == .draftWritten(.fileChanged, draft: Self.targetDraft))
        let outcome = owner.update { $0.returnClicks = .two }
        #expect(outcome == .written, "the owner's own file is still what it read")
        #expect(files.writes.last?.url == OwnerFixtures.fileURL, "the update goes to the owner's own file")
        #expect(!files.writes.contains { $0.url == Self.target }, "the file the session read is not written")
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        #expect(reread.config.returnClicks == .two, "the update is in the owner's own file")
    }
}

/// A field the owner holds in memory, which Edit Bar does not edit, is put on the document Edit Bar hands it,
/// while every other field of that document stays as it is. The fields the owner holds are the ones it
/// changed since the file last agreed with it, so a value another hand put in the file is not carried back,
/// and a save that wrote the file ends the carry.
@Suite("The config owner carries a held change onto a document")
struct ConfigOwnerEditedFileCarryTests {
    /// A session on the shown group of `config` with one item removed, which is the edit a save below makes.
    /// The remove is on its own line, since a mutating call cannot sit inside a check.
    private func edited(_ config: ConfigDocument) throws -> EditSession {
        var session = try EditFixtures.session(config, width: OwnerFixtures.editWidth)
        let outcome = session.remove(OwnerFixtures.removedItemID)
        #expect(outcome == .applied, "the edit was applied")
        return session
    }

    /// The function-keys items a session has removed its item from.
    private func keptFunctionKeys() -> [BarItem] {
        PrebuiltGroups.functionKeys.items.filter { $0.id != OwnerFixtures.removedItemID }
    }

    /// Input: a file whose `bar.returnSeconds` is 3, so the run holds `.fileHasWarnings`, one held update of
    /// `appViewsTakeOver`, and the config of that file handed to the carry. Expected: the carried document
    /// holds `appViewsTakeOver == false` and gives back the groups, the unused items, the main view and the
    /// return clicks as they were. Why: the owner puts the field it holds on a document of the bar and leaves
    /// every other field of it alone.
    @Test("a held field is carried")
    func aHeldFieldIsCarried() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileHasWarnings), "the file is never written over while it is held")
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let carried = owner.carryingHeld(parsed.config)
        #expect(carried.appViewsTakeOver == false, "the held field is put on the document")
        #expect(carried.groups == parsed.config.groups, "the groups are the ones the document was given")
        #expect(carried.unused == parsed.config.unused, "the unused items are the ones given")
        #expect(carried.mainView == parsed.config.mainView, "the main view is the one given")
        #expect(carried.returnClicks == parsed.config.returnClicks, "the return clicks are the ones given")
    }

    /// Input: a clean file the owner started on, no update at all, and another document it never read.
    /// Expected: `owner.carryingHeld(doc) == doc`. Why: with nothing held the owner puts nothing on a
    /// document, so the bar keeps the document Edit Bar made.
    @Test("nothing held carries nothing")
    func nothingHeldCarriesNothing() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "the file at the start is the one the owner read")
        let document = OwnerFixtures.otherDocument
        #expect(owner.carryingHeld(document) == document, "the document is given back as it was")
    }

    /// Input: a clean file, another hand writes other valid bytes over it, one update that is held as
    /// `fileChanged`, and the config of that hand-edited file handed to the carry. Expected: the carried
    /// document holds `appViewsTakeOver == false` and keeps the hand edit of `mainView` and `returnClicks`.
    /// Why: only a value the owner itself holds since the file last agreed with it is carried, so the stale
    /// launch values of two fields the owner never changed are not put back.
    @Test("a hand edit is not carried back")
    func aHandEditIsNotCarriedBack() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let foreign = try OwnerFixtures.cleanFile(OwnerFixtures.otherDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        files.files[OwnerFixtures.fileURL] = foreign
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileChanged), "a file another hand changed is never written over")
        let parsed = try #require(WarningFixtures.parsedFile(foreign))
        let carried = owner.carryingHeld(parsed.config)
        #expect(carried.appViewsTakeOver == false, "the owner's own held change is carried")
        #expect(carried.mainView == PrebuiltGroups.mediaKeys.id, "the hand edit of the main view stays")
        #expect(carried.returnClicks == .two, "the hand edit of the return clicks stays")
    }

    /// Input: the file with the bad `bar.returnSeconds`, one held update, an edited session on it and the
    /// save at Done on the owner's own file, then the carry of the config the session started from. Expected:
    /// `.written` and then `appViewsTakeOver == true` in the carried document. Why: a save that wrote the
    /// file ends the carry, since the file and the owner agree again after it and nothing is held.
    @Test("a written save ends the carry")
    func aWrittenSaveEndsTheCarry() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileHasWarnings), "the file is held while it warns")
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try edited(parsed.config)
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(saved == .written)
        #expect(owner.hold == nil, "a written save clears the hold")
        let carried = owner.carryingHeld(parsed.config)
        #expect(carried.appViewsTakeOver == true, "nothing is held after a save that wrote the file")
    }

    /// Input: as the held field test, but the carried document is the config of an edited session with one
    /// item removed. Expected: the carried document holds `appViewsTakeOver == false` beside the groups and
    /// the unused items of that session's config, so the removed item stays off the group. Why: the groups
    /// and the unused items belong to the document Edit Bar made, and the carry never touches them.
    @Test("a carry never touches the groups")
    func aCarryNeverTouchesTheGroups() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileHasWarnings), "the file is held while it warns")
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try edited(parsed.config)
        let carried = owner.carryingHeld(session.resultingConfig)
        #expect(carried.groups == session.resultingConfig.groups, "the groups stay the ones passed in")
        #expect(carried.unused == session.resultingConfig.unused, "the unused items stay as they were")
        #expect(carried.appViewsTakeOver == false, "the held field is still carried")
        let carriedItems = try #require(carried.items(for: PrebuiltGroups.functionKeys.id))
        #expect(carriedItems == keptFunctionKeys(), "the item the session removed stays off the group")
    }

    /// Input: a clean file the owner started on, one update that is written (`appViewsTakeOver` becomes false),
    /// then another hand writes the file back with `appViewsTakeOver` true, and the config of that file is handed
    /// to the carry. Expected: the carried document holds `appViewsTakeOver == true`, the value the file holds,
    /// since the owner holds no change of that field. Why: a write moves the sync point to what it wrote, so a
    /// value the owner wrote and another hand changed back is not one the owner holds, and the carry does not
    /// put the owner's old value back over the hand edit.
    @Test("a write moves the sync point, so a value another hand put back is not carried")
    func aWriteMovesTheSyncPoint() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let written = owner.update { $0.appViewsTakeOver = false }
        #expect(written == .written, "the file is what the owner read, so the change is written")
        var handEdited = OwnerFixtures.baseDocument
        handEdited.appViewsTakeOver = true
        let foreign = try OwnerFixtures.cleanFile(handEdited)
        files.files[OwnerFixtures.fileURL] = foreign
        let parsed = try #require(WarningFixtures.parsedFile(foreign))
        let carried = owner.carryingHeld(parsed.config)
        #expect(carried.appViewsTakeOver == true, "the hand edit stays, since the owner holds no such change")
    }
}
