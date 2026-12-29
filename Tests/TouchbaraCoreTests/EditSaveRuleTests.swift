import Foundation
import Testing

@testable import TouchbaraCore

@Suite("Saving the edit draft")
struct EditSaveRuleTests {
    private let fileURL = URL(fileURLWithPath: "/virtual/Touchbara/config.json")
    /// Where a draft goes when no draft is there yet, and the second name when the first one is taken.
    private let draftURL = URL(fileURLWithPath: "/virtual/Touchbara/config.draft.json")
    private let secondDraftURL = URL(fileURLWithPath: "/virtual/Touchbara/config.draft-2.json")
    private let entry = Data("entry bytes".utf8)
    private let refusedMessage = "Could not save config.json, and the draft could not be written beside it."

    /// A loaded config, and a draft that differs from it only by one unused item.
    private func loadedAndDraft() -> (loaded: ConfigDocument, draft: ConfigDocument) {
        let loaded = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, barHeight: 52)
        let draft = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            unused: [EditFixtures.button("x-app", title: "App")], barHeight: 52)
        return (loaded, draft)
    }

    /// The file names of the successful writes, in order.
    private func writtenNames(_ files: FakeConfigFiles) -> [String] {
        files.writes.map { $0.url.lastPathComponent }
    }

    @Test("nothing is written when the draft equals the loaded config")
    func unchangedDraftWritesNothing() {
        let (loaded, _) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        let outcome = EditSave.save(
            draft: loaded, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .unchanged)
        #expect(files.writes.isEmpty)
    }

    @Test("a changed draft backs up the file first, then replaces it with the draft")
    func changedDraftIsWritten() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .written)
        #expect(writtenNames(files) == ["config.json.bak", "config.json"])
        #expect(files.writes.first?.data == entry)
        let written = files.writes.last?.data ?? Data()
        #expect(ConfigParser.parse(written) == .document(draft))
    }

    @Test("when the file changed on disk, the draft goes beside it and the file is left as it was")
    func changedFileGetsDraft() {
        let (loaded, draft) = loadedAndDraft()
        let onDisk = Data("changed on disk".utf8)
        let files = FakeConfigFiles(files: [fileURL: onDisk])
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.fileChanged, draft: draftURL))
        #expect(writtenNames(files) == ["config.draft.json"])
        let directory = fileURL.deletingLastPathComponent()
        #expect(files.writes.first?.url.deletingLastPathComponent() == directory)
        #expect(files.files[fileURL] == onDisk)
        let written = files.writes.last?.data ?? Data()
        #expect(ConfigParser.parse(written) == .document(draft))
    }

    @Test("when the file was deleted since the session started, the draft goes where the file was")
    func deletedFileGetsDraft() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles()
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.fileChanged, draft: draftURL))
        #expect(writtenNames(files) == ["config.draft.json"])
        #expect(files.files[fileURL] == nil)
    }

    @Test("a file created after the session started is not overwritten; the draft goes beside it")
    func fileCreatedSinceStartGetsDraft() {
        let (loaded, draft) = loadedAndDraft()
        let created = Data("created by someone else".utf8)
        let files = FakeConfigFiles(files: [fileURL: created])
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: nil, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.fileChanged, draft: draftURL))
        #expect(writtenNames(files) == ["config.draft.json"])
        #expect(files.files[fileURL] == created)
    }

    @Test("a read error never overwrites the config file; the draft goes beside it")
    func readErrorNeverOverwrites() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        files.failingReadNames = ["config.json"]
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.readFailed, draft: draftURL))
        #expect(writtenNames(files) == ["config.draft.json"])
        #expect(files.files[fileURL] == entry)
    }

    @Test("when nothing in the folder can be read, nothing is written")
    func unreadableFolderWritesNothing() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        files.failsReads = true
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .failed(message: refusedMessage))
        #expect(files.writes.isEmpty)
    }

    @Test("an existing draft is never overwritten; the new draft takes the next free name")
    func existingDraftIsNeverOverwritten() {
        let (loaded, draft) = loadedAndDraft()
        let oldDraft = fileURL.deletingLastPathComponent().appendingPathComponent("config.draft.json")
        let earlier = Data("an earlier draft".utf8)
        let files = FakeConfigFiles(files: [fileURL: Data("changed on disk".utf8), oldDraft: earlier])
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.fileChanged, draft: secondDraftURL))
        #expect(writtenNames(files) == ["config.draft-2.json"])
        #expect(files.files[oldDraft] == earlier)
    }

    @Test("a draft name that cannot be read is skipped, since it cannot be known to be free")
    func unreadableDraftNameIsSkipped() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: Data("changed on disk".utf8)])
        files.failingReadNames = ["config.draft.json"]
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.fileChanged, draft: secondDraftURL))
        #expect(writtenNames(files) == ["config.draft-2.json"])
    }

    @Test("when every draft name is taken, the save fails and writes nothing")
    func draftNamesAreBounded() {
        let (loaded, draft) = loadedAndDraft()
        let folder = fileURL.deletingLastPathComponent()
        let onDisk = Data("changed on disk".utf8)
        var taken: [URL: Data] = [fileURL: onDisk]
        for name in draftNames(99) {
            taken[folder.appendingPathComponent(name)] = Data("old draft".utf8)
        }
        let files = FakeConfigFiles(files: taken)
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .failed(message: refusedMessage))
        #expect(files.writes.isEmpty)
        #expect(files.files[fileURL] == onDisk)
    }

    @Test("a second save replaces the one backup, and no other backup file is written")
    func repeatedSavesKeepOneBackup() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        _ = EditSave.save(draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        let afterFirst = files.files[fileURL] ?? Data()
        let second = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            unused: [EditFixtures.button("y-app", title: "Second")], barHeight: 52)
        let outcome = EditSave.save(
            draft: second, loaded: draft, entryData: afterFirst, fileURL: fileURL, access: files)
        #expect(outcome == .written)
        #expect(writtenNames(files) == ["config.json.bak", "config.json", "config.json.bak", "config.json"])
        #expect(files.files[fileURL.appendingPathExtension("bak")] == afterFirst)
    }

    /// The draft names in the order a save tries them: config.draft.json, then config.draft-2.json and so on.
    private func draftNames(_ count: Int) -> [String] {
        (1...count).map { $0 == 1 ? "config.draft.json" : "config.draft-\($0).json" }
    }

    @Test("a config file that did not exist when the session started is created with the draft")
    func missingFileIsCreated() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles()
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: nil, fileURL: fileURL, access: files)
        #expect(outcome == .written)
        #expect(writtenNames(files) == ["config.json"])
    }

    @Test("a file that cannot be backed up is not overwritten, and the draft goes beside it")
    func backupFailureKeepsFile() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        files.failingFileNames = ["config.json.bak"]
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.writeFailed, draft: draftURL))
        #expect(writtenNames(files) == ["config.draft.json"])
        #expect(files.files[fileURL] == entry)
    }

    @Test("when the config file cannot be written, the draft goes beside it and the old file stays")
    func failedWriteGetsDraft() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        files.failingFileNames = ["config.json"]
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        #expect(outcome == .draftWritten(.writeFailed, draft: draftURL))
        #expect(writtenNames(files) == ["config.json.bak", "config.draft.json"])
        #expect(files.files[fileURL] == entry)
    }

    @Test("when neither the file nor the draft can be written, the save fails and names the file")
    func bothWritesFailing() {
        let (loaded, draft) = loadedAndDraft()
        let files = FakeConfigFiles(files: [fileURL: entry])
        files.failingFileNames = ["config.json", "config.draft.json"]
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        guard case .failed(let message) = outcome else {
            Issue.record("expected a failed save, got \(outcome)")
            return
        }
        #expect(message.contains("config.json"))
        #expect(files.files[fileURL] == entry)
    }

    @Test("when the file changed and the draft cannot be written, the save fails and names the file")
    func changedFileAndFailedDraft() {
        let (loaded, draft) = loadedAndDraft()
        let onDisk = Data("changed on disk".utf8)
        let files = FakeConfigFiles(files: [fileURL: onDisk])
        files.failingFileNames = ["config.draft.json"]
        let outcome = EditSave.save(
            draft: draft, loaded: loaded, entryData: entry, fileURL: fileURL, access: files)
        guard case .failed(let message) = outcome else {
            Issue.record("expected a failed save, got \(outcome)")
            return
        }
        #expect(message.contains("config.json"))
        #expect(files.files[fileURL] == onDisk)
        #expect(files.writes.isEmpty)
    }
}
