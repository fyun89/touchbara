import Foundation
import Testing

@testable import TouchbaraCore

/// The launch flow for a config file in the old format: the warning, the failed backup and Quit. The asker is
/// scripted, and the file and the folder are checked after each answer.
@Suite("Startup flow for an old-format config file")
struct ConfigStartupTests {
    typealias Support = ConfigSetAsideSupport

    /// Input: a version 1 file, and an asker that keeps a backup. Expected: the warning is shown once and no other
    /// question is asked. The app starts on the defaults with access open, and the one-time note names
    /// config.v1.json.bak. The backup keeps the old bytes, and the path holds the defaults. Why: the old
    /// settings are kept beside the file and the bar starts from the defaults.
    @Test("an old file is set aside after the user keeps a backup, and the app starts on the defaults")
    func s1KeepBackupStartsOnDefaults() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker()
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == ConfigDocument.defaults)
            #expect(startup.message == nil)
            #expect(startup.access == .open)
            #expect(startup.note == setAsideNote(Support.backupName(1)))
            #expect(asker.oldFileFoundCount == 1)
            #expect(asker.questionCount == 1)
            let backup = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            #expect(ConfigParser.parse(try Support.read(config)) == .document(ConfigDocument.defaults))
        }
    }

    /// Input: a version 1 file, and config.v1.json.bak already taken. Expected: the note names config.v1-2.json.bak,
    /// the name the set-aside really used. Why: the note must name the backup that was made, not always the
    /// first name.
    @Test("with config.v1.json.bak taken, the note names config.v1-2.json.bak")
    func s1NoteNamesTheBackupUsed() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.takeNames([Support.backupName(1)], in: folder)
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: ScriptedAsker())
            let startup = try #require(outcome.startup)
            #expect(startup.note == setAsideNote(Support.backupName(2)))
        }
    }

    /// Input: a version 1 file, and the warning replaces it with a version 2 file while the warning is open.
    /// Expected: nothing is renamed and no backup appears. The load runs again, so the app starts on the changed
    /// file's settings with access open and no note. Why: a file that is no longer the old format when the user
    /// answers is left alone.
    @Test("a file changed while the warning is open is neither renamed nor replaced")
    func s1FileChangedWhileWarningIsOpenIsLeftAlone() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let changed = ConfigDocument(barHeight: 33, groups: PrebuiltGroups.all)
            let changedBytes = try changed.encoded()
            let asker = ScriptedAsker()
            asker.onOldFileFound = { replaceBytes(of: config, with: changedBytes) }
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == changed)
            #expect(startup.message == nil)
            #expect(startup.note == nil)
            #expect(startup.access == .open)
            #expect(try Support.read(config) == changedBytes)
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: a version 1 file, and an asker that quits at the warning. Expected: the outcome is quit, the warning
    /// was the only question asked, config.json keeps its bytes, and no backup or other file was made.
    /// Why: Quit leaves before anything is renamed or written, so the old settings stay where the user can
    /// fix them, and nothing is read further or written.
    @Test("Quit leaves the old file untouched, makes no backup, and asks nothing else")
    func s1QuitLeavesTheOldFileUntouched() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker(oldFileAnswer: .quit)
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: asker)
            #expect(outcome == .quit)
            #expect(asker.oldFileFoundCount == 1)
            #expect(asker.questionCount == 1)
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: a version 1 file, a first launch that quits at the warning, and a second launch whose asker keeps a
    /// backup. Expected: the first launch quits, the second asks the warning once, starts, and its note names
    /// config.v1.json.bak, which keeps the old bytes. Why: the quit changed nothing, so the next launch still finds
    /// the old format and asks again.
    @Test("after Quit the next launch asks again, and the backup names the old settings")
    func s1QuitThenNextLaunchAsksAgain() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let first = ScriptedAsker(oldFileAnswer: .quit)
            let quit = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: first)
            #expect(quit == .quit)
            let second = ScriptedAsker()
            let next = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: second)
            #expect(second.oldFileFoundCount == 1)
            #expect(second.questionCount == 1)
            let startup = try #require(next.startup)
            #expect(startup.note == setAsideNote(Support.backupName(1)))
            let backup = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: a version 1 file, and a write that fails on its first call, which is the set-aside's write. Expected:
    /// the asker is asked once with the reason, and Quit makes the outcome quit. The old file keeps its bytes, and
    /// nothing else is in the folder. Why: the old file stays where it is and the app exits on Quit.
    @Test("a failed backup asks with the reason, and Quit leaves the old file as it was")
    func s2QuitLeavesTheOldFileAsItWas() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker(backup: [.quit])
            let outcome = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: asker)
            #expect(outcome == .quit)
            #expect(asker.backupReasons.count == 1)
            #expect(asker.backupReasons.first?.hasPrefix("the new file could not be written: ") == true)
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: the same failed write, and an asker that continues with the new settings. Expected: the app starts on
    /// the defaults in memory, the menu message is the set-aside failure text with the reason, and the access
    /// is blocked with that same message. There is no note, and the old file keeps its bytes with no backup.
    /// Why: config.json is neither read nor written for the rest of the run.
    @Test(
        "continue starts on the defaults in memory, shows the reason, and blocks config.json for the run")
    func s3ContinueBlocksTheFileForTheRun() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker(backup: [.continueWithNewSettings])
            let outcome = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: asker)
            let startup = try #require(outcome.startup)
            #expect(startup.config == ConfigDocument.defaults)
            let message = try #require(startup.message)
            #expect(message.hasPrefix(Support.failurePrefix))
            #expect(message.hasSuffix(Support.failureSuffix))
            #expect(startup.access == .blocked(message: message))
            #expect(startup.note == nil)
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: a version 1 file whose first write fails, and the user quits at the failed-backup question.
    /// Expected: the outcome is quit and the file is untouched. A second launch on the same file asks the warning
    /// again, because nothing was changed. Why: the next launch asks again.
    @Test("after Quit the file is untouched, and the next launch asks again")
    func s5NextLaunchAsksAgain() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let first = ScriptedAsker(backup: [.quit])
            let quit = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: first)
            #expect(quit == .quit)
            let second = ScriptedAsker(backup: [.continueWithNewSettings])
            let next = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: second)
            #expect(next.startup != nil)
            #expect(first.oldFileFoundCount == 1)
            #expect(second.oldFileFoundCount == 1)
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
        }
    }
}
