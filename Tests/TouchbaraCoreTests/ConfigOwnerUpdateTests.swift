import Foundation
import Testing

@testable import TouchbaraCore

/// The config owner holds the config document of the running app and is the one place that writes config.json
/// for the settings the app changes by itself: a pin, a Settings row and the return time. A change it can
/// write safely reaches the file, one it cannot write is dropped or kept in memory.
@Suite("The config owner writes an implicit update")
struct ConfigOwnerUpdateTests {
    /// Input: a clean file and `update { $0.appViewsTakeOver = false }`. Expected: `.written`, one write to
    /// config.json, the written bytes read back as the owner's document, and no hold. Why: the owner writes
    /// the whole document, so the change reaches the file and the document it holds is the file's.
    @Test("a change is written to the file")
    func aChangeIsWrittenToTheFile() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .written)
        #expect(OwnerFixtures.writtenNames(files) == ["config.json"])
        let written = try #require(files.files[OwnerFixtures.fileURL])
        #expect(ConfigParser.parse(written) == .document(owner.document))
        #expect(owner.document.appViewsTakeOver == false)
        #expect(owner.hold == nil)
    }

    /// Input: one written update. Expected: no write names config.json.bak and no config.draft.json is
    /// written. Why: an implicit write only ever replaces the file, so neither the Edit Bar backup nor a
    /// draft beside the file appears from it.
    @Test("no backup file is written")
    func noBackupFileIsWritten() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .written)
        let names = OwnerFixtures.writtenNames(files)
        #expect(!names.contains("config.json.bak"), "\(names)")
        #expect(!names.contains("config.draft.json"), "\(names)")
    }

    /// Input: a clean file and `update { _ in }`, which changes nothing. Expected: `.unchanged`, no write and
    /// no read after the one at the start. Why: a change that leaves the document as it was has nothing to
    /// write, so the file is not read again for it.
    @Test("a change that changes nothing is unchanged")
    func aChangeThatChangesNothingIsUnchanged() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let readsAtStart = files.reads
        #expect(readsAtStart == 1, "the owner reads the file once at the start")
        let outcome = owner.update { _ in }
        #expect(outcome == .unchanged)
        #expect(files.writes == 0)
        #expect(files.reads == readsAtStart, "no read was made for the unchanged change")
    }

    /// Input: a file with an unknown key `shadow` in `bar`, an unknown key `note` at the top level and a
    /// hand-edited function-keys group, and `update { $0.returnClicks = .two }`. Expected: `.written`, and
    /// the written file keeps both unknown keys, the hand-edited group and its custom item, with the new
    /// return clicks. Why: the owner writes the document it holds, so every key the reader kept and every
    /// group of the file goes back out with the change.
    @Test("kept keys and a hand-edited group survive an update")
    func keptKeysAndAHandEditedGroupSurviveAnUpdate() throws {
        let bytes = try OwnerFixtures.handEditedFile()
        let startup = OwnerFixtures.startup(on: bytes)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(startup: startup, access: files)
        #expect(owner.document == startup.config, "the owner starts on what the file reads as")
        #expect(WarningFixtures.sortedFields(startup.warnings) == ["bar.shadow", "note"], "the kept keys")
        let outcome = owner.update { $0.returnClicks = .two }
        #expect(outcome == .written)
        let written = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.kept == OwnerFixtures.keptKeys, "both unknown keys are written back")
        #expect(reread.config.groups == OwnerFixtures.handEditedGroups, "the hand-edited group survives")
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems.first == OwnerFixtures.customItem, "the custom item is on the group")
        #expect(reread.config.returnClicks == .two, "the return clicks of the update")
    }

    /// Input: a file at the default 5 seconds, or at 60 for that case, and an update to each of the five
    /// values the file allows. Expected: `.written`, and the written file holds the value. Why: the owner
    /// writes every value the file allows, so no allowed return time is refused.
    @Test("each allowed returnSeconds is written", arguments: [5, 7, 10, 30, 60])
    func eachAllowedReturnSecondsIsWritten(seconds: Int) throws {
        var starting = OwnerFixtures.baseDocument
        starting.returnSeconds = OwnerFixtures.startingReturnSeconds(for: seconds)
        let bytes = try starting.encoded()
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let outcome = owner.update { $0.returnSeconds = seconds }
        #expect(outcome == .written, "\(seconds)")
        let written = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.returnSeconds == seconds, "\(seconds)")
    }

    /// Input: a clean file and `update { $0.returnSeconds = 3 }`, a value the file does not allow. Expected:
    /// `.refused` with a message that names the field, the document as it was, no write and no subscriber.
    /// Why: the owner never writes a value the reader would warn on, so `encoded()` writing 3 today is not a
    /// reason to write it: the change is dropped instead.
    @Test("a returnSeconds the file does not allow is refused")
    func aReturnSecondsTheFileDoesNotAllowIsRefused() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Settings"))
        let outcome = owner.update { $0.returnSeconds = 3 }
        guard case .refused(let message) = outcome else {
            Issue.record("expected the change to be refused, got \(outcome)")
            return
        }
        #expect(message.contains("returnSeconds"), Comment(rawValue: message))
        #expect(owner.document.returnSeconds == OwnerFixtures.baseDocument.returnSeconds)
        #expect(files.writes.isEmpty)
        #expect(log.calls.isEmpty)
    }

    /// Input: no file at the config path, the defaults as the startup config, and one update. Expected:
    /// `.written`, the file now exists, and the event's previousData is nil. Why: the owner creates the file
    /// when there is none, and an event of a file it created has no bytes to report as the ones before.
    @Test("an update on a file with no file creates it")
    func anUpdateOnAFileWithNoFileCreatesIt() throws {
        let files = FakeConfigFiles()
        let owner = OwnerFixtures.owner(on: nil, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Settings"))
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .written)
        #expect(files.files[OwnerFixtures.fileURL] != nil, "the file is there now")
        #expect(log.events(of: "Settings").first?.previousData == nil, "there were no bytes before")
    }

    /// Input: a clean file and two updates in a row. Expected: both `.written`, two writes, and the second
    /// event's previousData is the first event's data. Why: the baseline moves with each write, so the
    /// second update reads the file the first one wrote and takes it for its own, not for a foreign change.
    @Test("two updates in a row both write")
    func twoUpdatesInARowBothWrite() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Settings"))
        let first = owner.update { $0.appViewsTakeOver = false }
        let second = owner.update { $0.returnClicks = .two }
        #expect(first == .written)
        #expect(second == .written)
        #expect(files.writes.count == 2)
        #expect(log.events(of: "Settings").count == 2)
        let events = log.events(of: "Settings")
        #expect(events[1].previousData == events[0].data, "the second write follows the first")
    }

    /// Input: a clean file, two subscribers and one written update. Expected: each subscriber is called once,
    /// in the order they subscribed, with the owner's document, the written bytes and the bytes the file held
    /// before. Why: every subscriber is told of every write that reached the file, once and in order.
    @Test("a written update tells every subscriber once in order")
    func aWrittenUpdateTellsEverySubscriberOnceInOrder() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Settings"))
        owner.subscribe(log.handler("Edit Bar"))
        let outcome = owner.update { $0.appViewsTakeOver = false }
        #expect(outcome == .written)
        #expect(log.calledNames == ["Settings", "Edit Bar"], "the order they subscribed")
        let written = try #require(files.files[OwnerFixtures.fileURL])
        let expected = ConfigWriteEvent(
            document: owner.document, data: written, previousData: bytes)
        #expect(log.events(of: "Settings") == [expected])
        #expect(log.events(of: "Edit Bar") == [expected])
    }

    /// Input: one held update on a file another hand changed, one refused update and one unchanged update.
    /// Expected: no subscriber is called at all. Why: only a write that reached the file is news, so a change
    /// that stayed in memory, was dropped or changed nothing tells nobody.
    @Test("a held, a refused or an unchanged update tells nobody")
    func aHeldRefusedOrUnchangedUpdateTellsNobody() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let foreign = Data("changed by another hand".utf8)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Settings"))
        files.files[OwnerFixtures.fileURL] = foreign
        let held = owner.update { $0.appViewsTakeOver = false }
        let refused = owner.update { $0.returnSeconds = 3 }
        let unchanged = owner.update { _ in }
        #expect(held == .heldInMemory(.fileChanged))
        guard case .refused = refused else {
            Issue.record("expected the change to be refused, got \(refused)")
            return
        }
        #expect(unchanged == .unchanged)
        #expect(log.calls.isEmpty)
    }
}
