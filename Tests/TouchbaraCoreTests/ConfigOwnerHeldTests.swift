import Foundation
import Testing

@testable import TouchbaraCore

/// The config owner keeps a change in memory when the file may not be written: the launch flow blocked it,
/// the file could not be used, it loaded with warnings a write would overwrite or drop, another hand
/// changed it, or the file could not be read or written just now. Every held change stays in the document,
/// so a later write takes it out with the rest.
@Suite("The config owner keeps a change in memory when the file may not be written")
struct ConfigOwnerHeldTests {
    /// The menu message of a file the launch flow blocked for the run.
    private static let message = "Could not write the new config file: test."

    /// The reason the owner gives for a file in the old format, which it never writes over.
    private static let oldFormatReason = "The file is in the old format."

    /// Input: a start whose access is blocked, over a store that holds the file, and one update. Expected:
    /// `hold` is the blocked reason, the update is held with it, the document holds the change, and nothing
    /// is read or written, not even at the start. Why: a blocked file is never used again.
    @Test("a blocked file is never read or written")
    func aBlockedFileIsNeverReadOrWritten() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let store = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let state = ConfigFileAccessState.blocked(message: Self.message)
        let startup = OwnerFixtures.startup(config: .defaults, message: Self.message, access: state)
        let access = GatedConfigFiles(base: store, state: state)
        let owner = OwnerFixtures.owner(startup: startup, access: access)
        #expect(owner.hold == .blocked(message: Self.message))
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.blocked(message: Self.message)))
        #expect(owner.document.appViewsTakeOver == false, "the change is kept in memory")
        #expect(store.reads == 0, "no read at the start and none since")
        #expect(store.writes == 0)
    }

    /// Input: a start with the message of a file that could not be used, over a store that holds the file,
    /// and one update. Expected: `hold` is that reason, the update is held with it, and nothing is read or
    /// written.
    /// Why: a file the launch flow could not use is never read or written for the rest of the run.
    @Test("an unusable file is never read or written")
    func anUnusableFileIsNeverReadOrWritten() throws {
        let store = RecordingFiles()
        let startup = OwnerFixtures.startup(config: .defaults, message: "bad file")
        let owner = OwnerFixtures.owner(startup: startup, access: store)
        #expect(owner.hold == .fileUnusable(message: "bad file"))
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.fileUnusable(message: "bad file")))
        #expect(owner.document.appViewsTakeOver == false, "the change is kept in memory")
        #expect(store.reads == 0)
        #expect(store.writes == 0)
    }

    /// Input: a file whose `bar.returnSeconds` is 3, which the reader warns about, and one update. Expected:
    /// `hold` is `fileHasWarnings`, the update is held with it, the file is untouched and the document holds
    /// the change. Why: a write would replace the hand-edited value with its default, so the file is never
    /// written over one the owner was warned about.
    @Test("a file with a bad value is never overwritten")
    func aFileWithABadValueIsNeverOverwritten() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings)
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.appViewsTakeOver == false, "the change is kept in memory")
    }

    /// Input: a file with one unknown key inside its group, which the reader does not keep, and one update.
    /// Expected: `hold` is `fileHasWarnings`, the update is held with it, and the file is untouched. Why: a
    /// write would drop the key, so a file with a key inside a group is never written over.
    @Test("a file with an unknown key in a group is never overwritten")
    func aFileWithAnUnknownKeyInAGroupIsNeverOverwritten() throws {
        let bytes = OwnerFixtures.unknownGroupKeyFile
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings)
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.appViewsTakeOver == false, "the change is kept in memory")
    }

    /// Input: a file with an unknown key in `bar` and one at the top level, and no other warning. Expected:
    /// no hold at the start. Why: a write keeps those keys, so nothing is lost by writing the file and the
    /// owner writes it. The update itself is checked in the update tests.
    @Test("a file with only kept keys is written")
    func aFileWithOnlyKeptKeysIsWritten() throws {
        let bytes = try OwnerFixtures.keptKeysFile()
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "kept keys are kept by a write, so they are no reason to hold")
    }

    /// Input: the bytes of an old-format file, the defaults as the startup config and no message, and one
    /// update. Expected: `hold` is the old format reason, the update is held with it and nothing is written.
    /// Why: the owner never writes over a file it does not read as version 2.
    @Test("an old format file is never written")
    func anOldFormatFileIsNeverWritten() throws {
        let bytes = OwnerFixtures.oldFormatFile
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileUnusable(message: Self.oldFormatReason))
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.fileUnusable(message: Self.oldFormatReason)))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes)
    }

    /// Input: a clean file at the start, another hand writes other valid bytes over it, and one update.
    /// Expected: the update is held as `fileChanged`, nothing is written, the foreign bytes are untouched and
    /// no draft appears beside the file, while the document holds the change. Why: a file the owner is no
    /// longer sure of is never written over, and a draft beside it is the Edit Bar save's way, not this one.
    @Test("a file that changed since the start is not written")
    func aFileThatChangedSinceTheStartIsNotWritten() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let foreign = try OwnerFixtures.cleanFile(OwnerFixtures.otherDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        files.files[OwnerFixtures.fileURL] = foreign
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.fileChanged))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == foreign, "the foreign bytes are untouched")
        #expect(files.files[OwnerFixtures.draftURL] == nil, "no draft is written beside the file")
        #expect(owner.document.appViewsTakeOver == false, "the change is kept in memory")
    }

    /// Input: a file that holds a document different from the startup config when the owner starts, and one
    /// update. Expected: `hold` is `fileChanged` at the start, the update is held with it and nothing is
    /// written. Why: the owner only writes a file that is still what it read at the start.
    @Test("a file that changed before the owner started is held")
    func aFileThatChangedBeforeTheOwnerStartedIsHeld() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.otherDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let startup = OwnerFixtures.startup(config: OwnerFixtures.baseDocument)
        let owner = OwnerFixtures.owner(startup: startup, access: files)
        #expect(owner.hold == .fileChanged)
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.fileChanged))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes)
    }

    /// Input: a clean file at the start, then every read fails, and one update. Expected: the update is held
    /// as unreadable with a reason, nothing is written and `hold` stays nil. Why: a read that fails now is a
    /// hold of this change only, so the run is not held for the rest of it, and a later update writes again.
    @Test("a file that cannot be read is held")
    func aFileThatCannotBeReadIsHeld() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        files.failsReads = true
        let outcome = owner.update { $0.appViewsTakeOver = false }
        guard case .heldInMemory(.unreadable(let message)) = outcome else {
            Issue.record("expected the update to be held as unreadable, got \(outcome)")
            return
        }
        #expect(!message.isEmpty, "the reason says why the file could not be read")
        #expect(files.writes.isEmpty)
        #expect(owner.hold == nil, "one failed read holds no run")
        #expect(owner.document.appViewsTakeOver == false, "the change is kept in memory")
    }

    /// Input: a clean file whose writes fail, one update, then the file writes again and a second, different
    /// update. Expected: the first update is held as a failed write with the file as it was, the second is
    /// `.written`, and the written file holds both changes. Why: a failed write leaves the baseline where it
    /// was, so the next successful write takes the whole document out, the held change included.
    @Test("a failed write is held and the next update writes both")
    func aFailedWriteIsHeldAndTheNextUpdateWritesBoth() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        files.failingFileNames = ["config.json"]
        let first = owner.update { $0.appViewsTakeOver = false }
        guard case .heldInMemory(.writeFailed(let message)) = first else {
            Issue.record("expected the update to be held as a failed write, got \(first)")
            return
        }
        #expect(!message.isEmpty, "the reason says why the file could not be written")
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is as it was")
        files.failingFileNames = []
        let second = owner.update { $0.returnClicks = .two }
        #expect(second == .written)
        let written = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appViewsTakeOver == false, "the held change goes out with it")
        #expect(reread.config.returnClicks == .two, "the second change")
    }

    /// Input: a clean file at the start, then the file holds text that is not JSON, and one update. Expected:
    /// the update is held as `fileChanged` and the file is untouched. Why: the owner never parses a file that
    /// is not what it last saw, so a file that became unusable is held like any other change.
    @Test("a file that became unusable after the start is held")
    func aFileThatBecameUnusableAfterTheStartIsHeld() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let junk = Data("not json".utf8)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        files.files[OwnerFixtures.fileURL] = junk
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .heldInMemory(.fileChanged))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == junk, "the file is untouched")
    }
}
