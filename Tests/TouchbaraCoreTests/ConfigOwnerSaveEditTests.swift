import Foundation
import Testing

@testable import TouchbaraCore

/// The config owner also writes the config file when Edit Bar saves. That save is the byte check of
/// `EditSave` unchanged, so a file that loaded with warnings is still written by it, and the owner only
/// moves on to the draft and tells its subscribers when the file was really replaced.
@Suite("The config owner saves an Edit Bar draft")
struct ConfigOwnerSaveEditTests {
    /// The menu message of a file the launch flow blocked for the run.
    private static let message = "Could not write the new config file: test."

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

    /// Input: a file whose `bar.returnSeconds` is 3, so the owner started on it with the hold
    /// `fileHasWarnings`, and a save of a draft with one item removed. Expected: `.written`, the backup first
    /// and then the file, the backup holding the old bytes, the hold cleared and the document the draft.
    /// Why: an explicit save writes even a file the reader warned about, since the user asked for it.
    @Test("a save on a file with warnings is written")
    func aSaveOnAFileWithWarningsIsWritten() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings)
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try edited(parsed.config)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        #expect(OwnerFixtures.writtenNames(files) == ["config.json.bak", "config.json"])
        #expect(files.writes.first?.data == bytes, "the backup holds the old bytes")
        #expect(owner.hold == nil, "a written save clears the hold")
        #expect(owner.document == session.resultingConfig, "the owner holds what it wrote")
    }

    /// Input: a written save with one subscriber. Expected: one event with the draft as its document, the
    /// bytes of the draft as its data and the entry bytes as its previousData. Why: every subscriber is told
    /// of the write that reached the file, and the entry bytes are the ones a session checks against from now
    /// on (`ConfigWriteEvent`, `EditSession.rebase`).
    @Test("a written save tells the subscribers")
    func aWrittenSaveTellsSubscribers() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        let session = try edited(owner.document)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        let draftBytes = try session.resultingConfig.encoded()
        let expected = ConfigWriteEvent(
            document: session.resultingConfig, data: draftBytes, previousData: bytes)
        #expect(log.events(of: "Edit Bar") == [expected])
    }

    /// Input: a session with no edits. Expected: `.unchanged`, no write and no subscriber. Why: the draft
    /// equals the config the session started with, so there is nothing to write (EditSave).
    @Test("an unchanged draft writes nothing")
    func anUnchangedDraftWritesNothing() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        let session = try EditFixtures.session(owner.document, width: OwnerFixtures.editWidth)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .unchanged)
        #expect(files.writes.isEmpty)
        #expect(log.calls.isEmpty)
    }

    /// Input: a file whose bytes are not the entry bytes the session started from, and a save. Expected: the
    /// draft goes beside the file as `.draftWritten(.fileChanged, draft:)`, while the owner's document and
    /// hold are as they were and no subscriber is told. Why: the owner only moves on when the file was really
    /// replaced, so a draft beside the file leaves the owner as it was.
    @Test("a changed file gets a draft beside it")
    func aChangedFileGetsADraftBesideIt() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let foreign = Data("changed by another hand".utf8)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let documentBefore = owner.document
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        files.files[OwnerFixtures.fileURL] = foreign
        let session = try edited(documentBefore)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .draftWritten(.fileChanged, draft: OwnerFixtures.draftURL))
        #expect(owner.document == documentBefore, "the owner keeps the document it had")
        #expect(owner.hold == .fileHasWarnings, "the hold is as it was")
        #expect(files.files[OwnerFixtures.fileURL] == foreign, "the file is left as it is")
        #expect(log.calls.isEmpty)
    }

    /// Input: an owner on a blocked access over a store, and a save. Expected: `.failed`, no write reaches
    /// the store and no subscriber is told. Why: a blocked file is never written, and a draft beside it
    /// cannot be written either, so the save fails.
    @Test("a blocked file fails the save")
    func aBlockedFileFailsTheSave() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let store = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let state = ConfigFileAccessState.blocked(message: Self.message)
        let startup = OwnerFixtures.startup(
            config: OwnerFixtures.baseDocument, message: Self.message, access: state)
        let access = GatedConfigFiles(base: store, state: state)
        let owner = OwnerFixtures.owner(startup: startup, access: access)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        let session = try edited(owner.document)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        guard case .failed(let message) = outcome else {
            Issue.record("expected the save to fail, got \(outcome)")
            return
        }
        #expect(message.contains("config.json"), Comment(rawValue: message))
        #expect(store.writes == 0, "no write reaches the store")
        #expect(log.calls.isEmpty)
    }

    /// Input: a save whose config file and whose draft name cannot be written. Expected: `.failed`, and the
    /// owner is as it was. Why: nothing could be written, so the owner does not move on and tells nobody.
    @Test("a write failure fails the save")
    func aWriteFailureFailsTheSave() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        files.failingFileNames = ["config.json", "config.draft.json"]
        let documentBefore = owner.document
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        let session = try edited(documentBefore)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        guard case .failed(let message) = outcome else {
            Issue.record("expected the save to fail, got \(outcome)")
            return
        }
        #expect(message.contains("config.json"), Comment(rawValue: message))
        #expect(owner.document == documentBefore, "the owner keeps the document it had")
        #expect(owner.hold == nil)
        #expect(log.calls.isEmpty)
    }

    /// Input: a clean file, a session that removes an item, an update the owner writes while the session is
    /// open, the rebase the app makes on the event, and the save at Done. Expected: `.written`, not a draft
    /// beside the file, and the written file holds both the removed item and the new main view. Why: the
    /// rebase moves the session on to the bytes the write left, so the save checks against the file that is
    /// there and the two changes meet in one write instead of the edit being lost.
    @Test("an implicit write while a session is open is not lost at Done")
    func anImplicitWriteWhileASessionIsOpenIsNotLostAtDone() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try edited(owner.document)
        let outcome = owner.update { $0.mainView = PrebuiltGroups.mediaKeys.id }
        #expect(outcome == .written)
        let event = try #require(log.events(of: "Edit Bar").first)
        let rebased = session.rebase(onto: event, entryData: bytes)
        let entryNow = try #require(rebased)
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: entryNow,
            fileURL: OwnerFixtures.fileURL)
        #expect(saved == .written, "the save writes over the file, not beside it")
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems == keptFunctionKeys(), "the item the session removed is off the group")
        #expect(reread.config.mainView == PrebuiltGroups.mediaKeys.id, "the main view the owner wrote")
    }

    /// Input: the same session and the same write, with no rebase call before the save. Expected:
    /// `.draftWritten(.fileChanged, draft:)`, and the file still holds the pin and not the removal. Why: the
    /// session still checks against the bytes that were there before the write, so the save takes the draft
    /// beside the file; that is why the app rebases on the event.
    @Test("without the rebase the save goes beside the file")
    func withoutTheRebaseTheSaveGoesBesideTheFile() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let session = try edited(owner.document)
        let outcome = owner.update { $0.mainView = PrebuiltGroups.mediaKeys.id }
        #expect(outcome == .written)
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(saved == .draftWritten(.fileChanged, draft: OwnerFixtures.draftURL))
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let items = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(items == PrebuiltGroups.functionKeys.items, "the item is still on the group")
        #expect(reread.config.mainView == PrebuiltGroups.mediaKeys.id, "the pin is in the file")
    }

    /// Input: a session whose entry bytes are the bytes of the file at its start, then another hand writes
    /// other valid bytes over the file, an update that is held, and the save at Done with the old entry
    /// bytes. Expected: the update is held as `fileChanged` and tells nobody, and the save gives the draft
    /// beside the file. Why: a foreign change stays a change, so the owner neither writes the file nor lets
    /// the session write over it.
    @Test("a foreign change before the session stays a change")
    func aForeignChangeBeforeTheSessionStaysAChange() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let foreign = try OwnerFixtures.cleanFile(OwnerFixtures.otherDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        let session = try edited(owner.document)
        files.files[OwnerFixtures.fileURL] = foreign
        let outcome = owner.update { $0.returnClicks = .two }
        #expect(outcome == .heldInMemory(.fileChanged))
        #expect(log.calls.isEmpty)
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(saved == .draftWritten(.fileChanged, draft: OwnerFixtures.draftURL))
    }
}
