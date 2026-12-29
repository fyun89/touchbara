import Foundation
import Testing

@testable import TouchbaraCore

/// The structured outcome of a set-aside: the reason, the menu text and the backup URL, which the startup flow tells
/// apart.
@Suite("Config set-aside outcome carries its reason, menu text and backup for the startup flow")
struct ConfigSetAsideOutcomeTests {
    typealias Support = ConfigSetAsideSupport

    /// The failure of `outcome`, or nil with a recorded issue when the outcome is not a failure.
    static func failure(of outcome: ConfigSetAsideOutcome) -> OldFileFailure? {
        guard case .failed(let failure) = outcome else {
            Issue.record("expected a failure, got \(outcome)")
            return nil
        }
        return failure
    }

    /// Input: a version 1 file, and every backup name taken. Expected: a failure with the all-names-taken reason, no
    /// backup URL, and the set-aside failure message built from that reason. Why: the old file is
    /// still at its path, so the flow still asks about the failed backup.
    @Test("with every backup name taken, the failure has the reason, no backup URL, and the failure text")
    func allNamesTakenFailureIsStructured() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.takeNames((1...99).map(Support.backupName), in: folder)
            let outcome = ConfigSetAside(fileURL: config).attempt()
            let failure = try #require(Self.failure(of: outcome))
            let expectedReason = "the backup names config.v1.json.bak to config.v1-99.json.bak are all taken"
            #expect(failure.reason == expectedReason)
            #expect(failure.oldSettingsAt == nil)
            #expect(failure.message == Support.failurePrefix + failure.reason + Support.failureSuffix)
        }
    }

    /// Input: a version 1 file, and a write that fails on its first call. Expected: a failure whose reason starts
    /// "the new file could not be written: ", with no backup URL, since the old file is back at its path and
    /// unchanged. Why: the flow tells the two failures apart by the URL, not by the text.
    @Test("a failed write with the old file back at its path has a reason and no backup URL")
    func restoredFailureHasNoBackupURL() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let writer = ScriptedWriter(failures: [1: FakeError.saveRefused])
            let outcome = ConfigSetAside(fileURL: config, write: writer.write).attempt()
            let failure = try #require(Self.failure(of: outcome))
            #expect(failure.reason.hasPrefix("the new file could not be written: "))
            #expect(failure.oldSettingsAt == nil)
            #expect(failure.message == Support.failurePrefix + failure.reason + Support.failureSuffix)
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: a version 1 file, and a write that puts another writer's file at config.json, so the old file cannot be
    /// put back. Expected: a failure whose backup URL is config.v1.json.bak, whose reason says the old file could not
    /// be put back from that name, and whose message ends by naming it. Why: the kept-backup alert takes its
    /// backup name from the URL.
    @Test("when the old file cannot be put back, the failure carries the backup URL and the message names it")
    func keptFailureCarriesTheBackupURL() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let writer = Support.otherWriterCreatesConfig(config, text: "written by another writer")
            let outcome = ConfigSetAside(fileURL: config, write: writer).attempt()
            let failure = try #require(Self.failure(of: outcome))
            let backup = try #require(failure.oldSettingsAt)
            #expect(backup.lastPathComponent == Support.backupName(1))
            #expect(failure.reason.contains("could not be put back from \(Support.backupName(1))"))
            let ending = Support.oldSettingsEnding(backupNamed: Support.backupName(1))
            #expect(failure.message == Support.failurePrefix + failure.reason + ending)
        }
    }

    /// Input: the same failed write, run once as an outcome and once through run(). Expected: run() gives the menu
    /// text of the outcome, so the two views cannot drift apart.
    /// Why: one rule, one home for the failure text.
    @Test("run() gives the same menu text as the structured failure")
    func runGivesTheOutcomeText() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let outcomeWriter = ScriptedWriter(failures: [1: FakeError.saveRefused])
            let outcome = ConfigSetAside(fileURL: config, write: outcomeWriter.write).attempt()
            let failure = try #require(Self.failure(of: outcome))
            let runWriter = ScriptedWriter(failures: [1: FakeError.saveRefused])
            let result = ConfigSetAside(fileURL: config, write: runWriter.write).run()
            #expect(result == .failed(message: failure.message))
        }
    }

    /// Input: a version 1 file with no backup yet. Expected: the outcome is a set-aside to config.v1.json.bak, which
    /// carries the backup URL the set-aside note names.
    /// Why: the success case gives the flow the backup it reports.
    @Test("a version 1 file gives a set-aside outcome that carries the backup URL")
    func successCarriesTheBackupURL() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            guard case .setAside(let backup) = ConfigSetAside(fileURL: config).attempt() else {
                Issue.record("expected a set-aside outcome")
                return
            }
            #expect(backup.lastPathComponent == Support.backupName(1))
        }
    }
}
