import Foundation
import Testing

@testable import TouchbaraCore

/// Records each question of the startup flow and answers from a script. A question with no scripted answer
/// records an issue and gets the answer that leaves the flow at once, so a test never waits on it.
final class ScriptedAsker: ConfigStartupAsker, @unchecked Sendable {
    private let oldFileAnswer: OldFileFoundAnswer
    private var backupAnswers: [BackupFailedAnswer]
    private var keptAnswers: [OldSettingsKeptAnswer]
    private var confirmAnswers: [Bool]
    private(set) var oldFileFoundCount = 0
    /// The reason of each backup failure question, in the order asked.
    private(set) var backupReasons: [String] = []
    /// The reason and the backup name of each old settings kept question, in the order asked.
    private(set) var keptQuestions: [(reason: String, backupName: String)] = []
    private(set) var confirmCount = 0
    /// Runs when the old file warning opens, so a test can change the file while the warning is open.
    var onOldFileFound: () -> Void = {}
    /// Runs when the Replace confirmation opens, so a test can change the file while it is open.
    var onConfirm: () -> Void = {}

    init(
        oldFileAnswer: OldFileFoundAnswer = .keepBackup, backup: [BackupFailedAnswer] = [],
        kept: [OldSettingsKeptAnswer] = [], confirm: [Bool] = []
    ) {
        self.oldFileAnswer = oldFileAnswer
        backupAnswers = backup
        keptAnswers = kept
        confirmAnswers = confirm
    }

    /// How many questions of any kind were asked.
    var questionCount: Int {
        oldFileFoundCount + backupReasons.count + keptQuestions.count + confirmCount
    }

    /// The old file warning, answered from the script: by default the user keeps the backup.
    func oldFileFound() -> OldFileFoundAnswer {
        oldFileFoundCount += 1
        onOldFileFound()
        return oldFileAnswer
    }

    func backupFailed(reason: String) -> BackupFailedAnswer {
        backupReasons.append(reason)
        return Self.next(&backupAnswers, fallback: .quit, for: "backupFailed")
    }

    func oldSettingsKept(reason: String, backupName: String) -> OldSettingsKeptAnswer {
        keptQuestions.append((reason: reason, backupName: backupName))
        return Self.next(&keptAnswers, fallback: .quit, for: "oldSettingsKept")
    }

    func confirmReplace() -> Bool {
        confirmCount += 1
        onConfirm()
        return Self.next(&confirmAnswers, fallback: false, for: "confirmReplace")
    }

    /// The next scripted answer, or `fallback` after an issue is recorded when the script has run out.
    private static func next<Value>(_ values: inout [Value], fallback: Value, for question: String) -> Value {
        guard !values.isEmpty else {
            Issue.record("the asker was asked \(question) with no scripted answer left")
            return fallback
        }
        return values.removeFirst()
    }
}

/// The config write for the flow tests. The calls listed in `failures`, numbered from 1, throw their error.
/// Every other call writes atomically, as the app does. Each call's URL is recorded, in order.
final class ScriptedWriter: @unchecked Sendable {
    private(set) var urls: [URL] = []
    private let failures: [Int: Error]

    init(failures: [Int: Error] = [:]) {
        self.failures = failures
    }

    func write(_ data: Data, to url: URL) throws {
        urls.append(url)
        if let error = failures[urls.count] {
            throw error
        }
        try ConfigSetAside.writeAtomically(data, to: url)
    }
}

/// An in-memory config file for the gate tests. It counts each read and write that reaches it, so a test
/// can see whether a gate let one through.
final class CountingConfigFiles: ConfigFileAccess, @unchecked Sendable {
    var files: [URL: Data]
    private(set) var reads = 0
    private(set) var writes = 0

    init(files: [URL: Data] = [:]) {
        self.files = files
    }

    func read(_ url: URL) throws -> Data? {
        reads += 1
        return files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        writes += 1
        files[url] = data
    }
}

/// Replaces the bytes of the file at `url`, and records an issue when the write fails. A test uses it
/// to change a file while a question of the startup flow is open.
func replaceBytes(of url: URL, with data: Data) {
    do {
        try data.write(to: url)
    } catch {
        Issue.record("could not change \(url.path): \(error)")
    }
}

/// The one-time note of a set-aside that used `backupName`, as the startup flow gives it.
func setAsideNote(_ backupName: String) -> String {
    "Config: the old settings file was replaced by the new format. It is kept as \(backupName)."
}

/// A store at `config` whose first write fails, so the set-aside fails and the old file is put back.
func storeWhoseFirstWriteFails(at config: URL) -> ConfigStore {
    ConfigStore(fileURL: config, write: ScriptedWriter(failures: [1: FakeError.saveRefused]).write)
}

extension ConfigStartupOutcome {
    /// The startup of a `.started` outcome, or nil for `.quit`.
    var startup: ConfigStartup? {
        if case .started(let startup) = self {
            return startup
        }
        return nil
    }
}
