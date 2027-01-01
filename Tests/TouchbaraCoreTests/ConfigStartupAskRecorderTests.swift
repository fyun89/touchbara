import Foundation
import Testing

@testable import TouchbaraCore

/// The recorder that tells the launch whether the old-config question was shown. Each test runs the startup flow with
/// a scripted asker inside the recorder, so the file decides which questions are asked, and the recorder reports it.
@Suite("Startup asks: the recorder that tells the launch whether a question was shown")
struct ConfigStartupAskRecorderTests {
    typealias Support = ConfigSetAsideSupport

    /// Input: a version 1 file, and an asker inside the recorder that keeps a backup. Expected: the recorder reports
    /// that a question was asked, the scripted asker was asked the warning once, and the app starts on the defaults.
    /// Why: a launch that showed the old-config warning must not also show the Dock offer.
    @Test("an old file set aside after a kept backup records that a question was asked")
    func keptBackupRecordsTheQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker()
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: recorder)
            #expect(outcome.startup != nil)
            #expect(asker.oldFileFoundCount == 1)
            #expect(recorder.askedAnyQuestion)
        }
    }

    /// Input: a version 1 file, and an asker inside the recorder that quits at the warning. Expected: the outcome is
    /// quit, and the recorder still reports that a question was asked. Why: the warning was shown even though the user
    /// left the app with it.
    @Test("a quit at the old file warning still records that a question was asked")
    func quitAtTheWarningRecordsTheQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let recorder = ConfigStartupAskRecorder(wrapping: ScriptedAsker(oldFileAnswer: .quit))
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: recorder)
            #expect(outcome == .quit)
            #expect(recorder.askedAnyQuestion)
        }
    }

    /// Input: a version 1 file whose set-aside fails before the file moves, and an asker inside the recorder that
    /// continues. Expected: the recorder reports the question, and the backup-failed question reached the scripted
    /// asker with its reason. Why: the old file is still at its path, so the user was asked, and that must count.
    @Test("a failed set-aside records that a question was asked, and the reason reaches the asker")
    func failedSetAsideRecordsTheBackupQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker(backup: [.continueWithNewSettings])
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: recorder)
            #expect(outcome.startup != nil)
            #expect(asker.backupReasons.count == 1)
            #expect(recorder.askedAnyQuestion)
        }
    }

    /// Input: a version 1 file, a failed first write, and a confirmed Replace. Expected: the recorder reports the
    /// question, and the confirmation reached the scripted asker once. Why: a Replace is a question the user answered,
    /// so the launch counts as having asked.
    @Test("a confirmed Replace records that a question was asked, and the confirmation reaches the asker")
    func confirmedReplaceRecordsTheQuestions() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let asker = ScriptedAsker(backup: [.replace], confirm: [true])
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(store: storeWhoseFirstWriteFails(at: config), asker: recorder)
            #expect(outcome.startup?.access == .open)
            #expect(asker.confirmCount == 1)
            #expect(recorder.askedAnyQuestion)
        }
    }

    /// Input: a version 1 file, and a first write that puts another writer's file at config.json, so the old settings
    /// are kept at a backup. Expected: the recorder reports the question, and the kept-settings question reached the
    /// scripted asker. Why: the user was shown the old-config notice, so the Dock offer must not follow it.
    @Test(
        "old settings kept at a backup record that a question was asked, and the question reaches the asker")
    func keptSettingsRecordTheQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let writer = Support.otherWriterCreatesConfig(config, text: "written by another writer")
            let asker = ScriptedAsker(kept: [.continueWithNewSettings])
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(
                store: ConfigStore(fileURL: config, write: writer), asker: recorder)
            #expect(outcome.startup != nil)
            #expect(asker.keptQuestions.count == 1)
            #expect(recorder.askedAnyQuestion)
        }
    }

    /// Input: a config file in the current format, and an asker inside the recorder. Expected: the app starts with no
    /// question asked, and the recorder reports none. Why: a launch without an old file must not count as having shown
    /// the old-config question, so the Dock offer may still show.
    @Test("a current config file records that no question was asked")
    func currentFileRecordsNoQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try ConfigDocument.defaults.encoded().write(to: config)
            let asker = ScriptedAsker()
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: recorder)
            #expect(outcome.startup != nil)
            #expect(asker.questionCount == 0)
            #expect(!recorder.askedAnyQuestion)
        }
    }

    /// Input: no config file at all, and an asker inside the recorder. Expected: the defaults are created, no question
    /// is asked, and the recorder reports none. Why: a first launch has no old file, so no old-config question shows.
    @Test("a missing config file records that no question was asked")
    func missingFileRecordsNoQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let asker = ScriptedAsker()
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: recorder)
            #expect(outcome.startup?.config == ConfigDocument.defaults)
            #expect(asker.questionCount == 0)
            #expect(!recorder.askedAnyQuestion)
        }
    }

    /// Input: a config file with an item type the reader does not know, and an asker inside the recorder. Expected: the
    /// app starts with a message, no question is asked, and the recorder reports none. Why: an unusable file is
    /// explained in the menu, not as an old-config question.
    @Test("an unusable config file records that no question was asked")
    func unusableFileRecordsNoQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Data(#"{"version":2,"unused":[{"type":"gizmo","id":"x"}]}"#.utf8).write(to: config)
            let asker = ScriptedAsker()
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: recorder)
            #expect(outcome.startup?.message != nil)
            #expect(asker.questionCount == 0)
            #expect(!recorder.askedAnyQuestion)
        }
    }

    /// Input: a config file with a field of the wrong type, and an asker inside the recorder. Expected: the file
    /// loads with warnings, no question is asked, and the recorder reports none. Why: warnings go to the menu and the
    /// notice, and they are not an old-config question.
    @Test("a file loaded with warnings records that no question was asked")
    func warnedFileRecordsNoQuestion() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Data(#"{"version":2,"bar":{"height":"tall"}}"#.utf8).write(to: config)
            let asker = ScriptedAsker()
            let recorder = ConfigStartupAskRecorder(wrapping: asker)
            let outcome = ConfigStartupFlow.run(store: ConfigStore(fileURL: config), asker: recorder)
            #expect(outcome.startup?.warnings.isEmpty == false)
            #expect(asker.questionCount == 0)
            #expect(!recorder.askedAnyQuestion)
        }
    }

    /// Input: a new recorder over a scripted asker, with the answers scripted for each question. Expected: a fresh
    /// recorder reports no question, and each question is passed to the scripted asker with its arguments and returns
    /// its answer unchanged. Why: the recorder only watches. It never changes what the user chose.
    @Test("each question reaches the wrapped asker with its arguments and returns its answer unchanged")
    func answersPassThroughUnchanged() {
        let asker = ScriptedAsker(
            oldFileAnswer: .quit, backup: [.replace], kept: [.continueWithNewSettings], confirm: [true])
        let recorder = ConfigStartupAskRecorder(wrapping: asker)
        #expect(!ConfigStartupAskRecorder(wrapping: ScriptedAsker()).askedAnyQuestion)
        #expect(recorder.oldFileFound() == .quit)
        #expect(recorder.backupFailed(reason: "the file is locked") == .replace)
        #expect(
            recorder.oldSettingsKept(reason: "the file was replaced", backupName: "config.v1.json.bak")
                == .continueWithNewSettings)
        #expect(recorder.confirmReplace())
        #expect(asker.backupReasons == ["the file is locked"])
        #expect(asker.keptQuestions.first?.backupName == "config.v1.json.bak")
        #expect(asker.confirmCount == 1)
    }
}
