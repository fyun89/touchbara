import Foundation
import Testing

@testable import TouchbaraCore

/// The launch flow for a config file in the old format: the Replace and kept-backup branches, and the
/// first-run cases. The asker is scripted, and the file and the folder are checked after each answer.
@Suite("Startup flow: Replace, the kept backup, and files that never ask")
struct ConfigStartupReplaceTests {
    typealias Support = ConfigSetAsideSupport

    /// Input: a version 1 file, a first write that fails, and then the user confirms Replace. Expected: the defaults
    /// replace the old file, and the app starts on them with access open, no message and no note. No backup is kept,
    /// and the confirmation is asked once. Why: Replace is the one deliberate destruction of a user file and needs the
    /// confirmation, and a success has nothing to report.
    @Test(
        "a confirmed Replace writes the defaults over the old file, keeps no backup, and starts with access open"
    )
    func s4ConfirmedReplaceWritesDefaults() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker(backup: [.replace], confirm: [true])
            let outcome = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == ConfigDocument.defaults)
            #expect(startup.message == nil)
            #expect(startup.note == nil)
            #expect(startup.access == .open)
            #expect(asker.confirmCount == 1)
            #expect(try Support.read(config) == ConfigDocument.defaults.encoded())
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: a first write that fails, then the user cancels the confirmation and chooses Continue. Expected: Cancel
    /// returns to the failure question with the same reason, Continue then blocks the file with the failure
    /// message, and the old bytes stay. Why: Cancel is the default button and leads back to that question.
    @Test("Cancel returns to the failure question, and Continue then blocks the file with the reason")
    func s4CancelReturnsToTheFailure() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker(backup: [.replace, .continueWithNewSettings], confirm: [false])
            let outcome = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(asker.confirmCount == 1)
            #expect(asker.backupReasons.count == 2)
            #expect(asker.backupReasons.first == asker.backupReasons.last)
            let message = try #require(startup.message)
            #expect(startup.access == .blocked(message: message))
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: a first write that fails, then a confirmed Replace whose write fails with a different error. Expected:
    /// the failed Replace returns to the failure question with the new reason, which differs from the first, and the
    /// old bytes stay. Why: a failed write leaves the old file unchanged and asks again.
    @Test(
        "a failed replace write returns to the failure question with the new reason, and the old bytes stay"
    )
    func s4FailedReplaceReturnsWithTheNewReason() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let failures: [Int: Error] = [1: FakeError.saveRefused, 2: CocoaError(.fileWriteNoPermission)]
            let writer = ScriptedWriter(failures: failures)
            let asker = ScriptedAsker(backup: [.replace, .quit], confirm: [true])
            let store = ConfigStore(fileURL: config, write: writer.write)
            let outcome = ConfigStartupFlow.run(store: store, asker: asker)
            #expect(outcome == .quit)
            try #require(asker.backupReasons.count == 2)
            #expect(asker.backupReasons[0] != asker.backupReasons[1])
            #expect(asker.backupReasons[1].hasPrefix("the new file could not be written: "))
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: a first write that fails, and the file is changed to text that is not JSON while the Replace
    /// confirmation is open. Expected: Replace finds the file no longer in the old format and replaces nothing. The
    /// load runs again, so the app starts with the reason the file cannot be used, access open, and the changed bytes
    /// stay. Why: a file changed while the question is open is neither renamed nor replaced.
    @Test("a file changed while the Replace confirmation is open is neither replaced nor renamed")
    func s4FileChangedWhileConfirmingIsLeftAlone() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let changed = Data("{ not json".utf8)
            let asker = ScriptedAsker(backup: [.replace], confirm: [true])
            asker.onConfirm = { replaceBytes(of: config, with: changed) }
            let outcome = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == ConfigDocument.defaults)
            let message = try #require(startup.message)
            #expect(message.contains("could not be used"))
            #expect(startup.access == .open)
            #expect(try Support.read(config) == changed)
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: a version 1 file, and a first write that puts another writer's file at config.json, so the old file
    /// cannot be put back. Expected: the asker is asked about the kept backup, with the name config.v1.json.bak, and
    /// never about a failed backup or a Replace. Continue starts on the defaults with a message that names the backup,
    /// and access is blocked. The backup keeps the old bytes, and config.json keeps the other writer's text.
    /// Why: there is nothing to replace, so Replace is not offered.
    @Test("when the old file cannot be put back, the asker names the backup and offers no Replace")
    func s6NamesTheBackupAndOffersNoReplace() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let otherText = "written by another writer"
            let writer = Support.otherWriterCreatesConfig(config, text: otherText)
            let asker = ScriptedAsker(kept: [.continueWithNewSettings])
            let outcome = ConfigStartupFlow.run(
                store: ConfigStore(fileURL: config, write: writer), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(asker.backupReasons.isEmpty)
            #expect(asker.confirmCount == 0)
            #expect(asker.keptQuestions.count == 1)
            #expect(asker.keptQuestions.first?.backupName == Support.backupName(1))
            let message = try #require(startup.message)
            #expect(message.hasSuffix(Support.oldSettingsEnding(backupNamed: Support.backupName(1))))
            #expect(startup.access == .blocked(message: message))
            #expect(startup.config == ConfigDocument.defaults)
            let backup = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            #expect(try Support.read(config) == Data(otherText.utf8))
        }
    }

    /// Input: the same race, and the user quits at the kept-backup question. Expected: the outcome is quit,
    /// the backup keeps the old bytes, and config.json keeps the other writer's text. Why: Quit exits and
    /// changes nothing else.
    @Test("Quit leaves the backup and the other writer's file as they are")
    func s6QuitLeavesTheBackupAndTheOtherFile() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let otherText = "written by another writer"
            let writer = Support.otherWriterCreatesConfig(config, text: otherText)
            let asker = ScriptedAsker(kept: [.quit])
            let outcome = ConfigStartupFlow.run(
                store: ConfigStore(fileURL: config, write: writer), asker: asker)
            #expect(outcome == .quit)
            #expect(asker.keptQuestions.count == 1)
            let backup = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            #expect(try Support.read(config) == Data(otherText.utf8))
        }
    }

    /// Input: no file at the config path. Expected: the defaults are created and the app starts on them, with access
    /// open and no message. The asker is never called. Why: a first run asks nothing.
    @Test("a missing file is created with the defaults, and the asker is never called")
    func s7MissingFileNeverAsks() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let asker = ScriptedAsker()
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == ConfigDocument.defaults)
            #expect(startup.message == nil)
            #expect(startup.access == .open)
            #expect(asker.questionCount == 0)
            #expect(FileManager.default.fileExists(atPath: config.path))
        }
    }

    /// Input: a valid version 2 file. Expected: it loads as it is, with access open and no message, and the asker is
    /// never called. Why: a valid file is used as it is today.
    @Test("a valid version 2 file loads as it is, and the asker is never called")
    func s7ValidFileNeverAsks() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let saved = ConfigDocument(barHeight: 33, groups: PrebuiltGroups.all)
            let bytes = try saved.encoded()
            try bytes.write(to: config)
            let asker = ScriptedAsker()
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == saved)
            #expect(startup.message == nil)
            #expect(startup.access == .open)
            #expect(asker.questionCount == 0)
            #expect(try Support.read(config) == bytes)
        }
    }

    /// Input: a file that is not JSON. Expected: the defaults are used with the reason in the message, access is open,
    /// the file is left as it is, and the asker is never called. Why: an unusable file is reported as it is
    /// today and is never set aside.
    @Test("an unusable file is reported as today, left as it is, and the asker is never called")
    func s7UnusableFileNeverAsks() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let bytes = Data("{ not json".utf8)
            try bytes.write(to: config)
            let asker = ScriptedAsker()
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == ConfigDocument.defaults)
            let message = try #require(startup.message)
            #expect(message.contains("could not be used"))
            #expect(startup.access == .open)
            #expect(asker.questionCount == 0)
            #expect(try Support.read(config) == bytes)
        }
    }
}
