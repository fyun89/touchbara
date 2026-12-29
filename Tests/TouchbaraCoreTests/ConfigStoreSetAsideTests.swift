import Foundation
import Testing

@testable import TouchbaraCore

@Suite("ConfigStore sets an old file aside, and the set-aside note is due only on the first run")
struct ConfigStoreSetAsideTests {
    /// A version 1 file: no version and no groups, with the version 1 keys barHeight, functionKeys and controls.
    static let oldFormatBytes = Data(#"{"barHeight":40,"functionKeys":[],"controls":[]}"#.utf8)

    /// Whether `outcome` is the set-aside outcome, the one that carries the backup the one-time note names.
    static func isSetAside(_ outcome: ConfigSetAsideOutcome) -> Bool {
        if case .setAside = outcome {
            return true
        }
        return false
    }

    /// Input: a version 1 file at the config path. Expected: load reports `.oldFileFound` and touches nothing. The
    /// separate set-aside call then gives `.setAside` with a backup named config.v1.json.bak that keeps the old bytes.
    /// The path then holds the version 2 defaults, and the folder holds only the file and the backup. Why: loading
    /// never renames a file, and the old settings are kept in a backup once the user has been asked.
    @Test("a version 1 file is set aside as config.v1.json.bak, and the path then holds the defaults")
    func oldFileIsSetAside() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Self.oldFormatBytes.write(to: file)
            let store = ConfigStore(fileURL: file)
            #expect(store.load() == .oldFileFound)
            let outcome = store.setAside()
            guard case .setAside(let backup) = outcome else {
                Issue.record("expected .setAside, got \(outcome)")
                return
            }
            #expect(backup.lastPathComponent == "config.v1.json.bak")
            let backupBytes = try Data(contentsOf: backup)
            #expect(backupBytes == Self.oldFormatBytes)
            let written = try Data(contentsOf: file)
            #expect(ConfigParser.parse(written) == .document(ConfigDocument.defaults))
            let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(names.sorted() == ["config.json", "config.v1.json.bak"])
        }
    }

    /// Input: a version 1 file, and a `config.v1.json.bak` already in the folder with other bytes. Expected: load
    /// reports `.oldFileFound`, and the set-aside goes to config.v1-2.json.bak while the first backup keeps its bytes.
    /// Why: a backup is never overwritten, so the lowest free name is used.
    @Test("with config.v1.json.bak taken, the backup goes to config.v1-2.json.bak and the first backup stays")
    func secondBackupNameWhenFirstIsTaken() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let firstBackup = directory.appending(path: "config.v1.json.bak")
            let earlier = Data("an earlier backup".utf8)
            try Self.oldFormatBytes.write(to: file)
            try earlier.write(to: firstBackup)
            let store = ConfigStore(fileURL: file)
            #expect(store.load() == .oldFileFound)
            let outcome = store.setAside()
            guard case .setAside(let backup) = outcome else {
                Issue.record("expected .setAside, got \(outcome)")
                return
            }
            #expect(backup.lastPathComponent == "config.v1-2.json.bak")
            let movedBytes = try Data(contentsOf: backup)
            #expect(movedBytes == Self.oldFormatBytes)
            let keptBytes = try Data(contentsOf: firstBackup)
            #expect(keptBytes == earlier)
        }
    }

    /// Input: a version 1 file, and a write that always fails. Expected: load reports `.oldFileFound` and writes
    /// nothing. The set-aside then gives `.failed` with a message that starts "Could not set the old config file
    /// aside: ". The old file is back at its path with its bytes, the write was tried once and nothing else was
    /// written, and the folder holds only the old file. Why: a failed set-aside leaves the old settings where they were
    /// and writes nothing beside them.
    @Test("a failed write leaves the old file byte for byte, writes nothing else, and reports the failure")
    func failedWriteLeavesTheOldFile() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Self.oldFormatBytes.write(to: file)
            let writes = EventLog()
            let store = ConfigStore(
                fileURL: file,
                write: { _, url in
                    writes.record(url.lastPathComponent)
                    throw FakeError.saveRefused
                })
            #expect(store.load() == .oldFileFound)
            #expect(writes.events.isEmpty)
            let outcome = store.setAside()
            guard case .failed(let failure) = outcome else {
                Issue.record("expected .failed, got \(outcome)")
                return
            }
            #expect(failure.message.hasPrefix("Could not set the old config file aside: "))
            #expect(writes.events.count == 1)
            #expect(writes.events.allSatisfy { $0.hasPrefix("config.staged-") })
            let bytes = try Data(contentsOf: file)
            #expect(bytes == Self.oldFormatBytes)
            let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(names == ["config.json"])
        }
    }

    /// Input: a version 1 file, which is loaded, set aside, and loaded again. Expected: the first load reports
    /// `.oldFileFound`, the set-aside gives `.setAside`, and the second load returns `.loaded` with the defaults,
    /// so the set-aside note is due on the first run only. The backup keeps the old bytes. Why: a later run must not
    /// set the file aside again, and the first set-aside is the one that is kept.
    @Test("after a successful set-aside, a second load reads the defaults and does not set aside again")
    func secondLoadIsLoaded() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Self.oldFormatBytes.write(to: file)
            let store = ConfigStore(fileURL: file)
            #expect(store.load() == .oldFileFound)
            #expect(Self.isSetAside(store.setAside()))
            #expect(store.load() == .loaded(ConfigDocument.defaults))
            let backup = try Data(contentsOf: directory.appending(path: "config.v1.json.bak"))
            #expect(backup == Self.oldFormatBytes)
        }
    }

    /// Input: no file at the config path. Expected: `.createdDefault` with the defaults, and the file holds the
    /// defaults. No backup is made, since there was no old file to keep. Why: a first run writes the defaults and sets
    /// nothing aside.
    @Test("a missing file is created with the defaults, and no backup is made")
    func missingFileGetsDefaultsWithoutBackup() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            #expect(ConfigStore(fileURL: file).load() == .createdDefault(ConfigDocument.defaults))
            let written = try Data(contentsOf: file)
            let expected = try ConfigDocument.defaults.encoded()
            #expect(written == expected)
            let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(names == ["config.json"])
        }
    }

    /// Input: a version 2 file with no version and no version 1 key. Expected: `.invalid` with the defaults and the
    /// reason "missing version". Why: the file is unusable, so it is neither overwritten nor set aside.
    @Test("a file with no version and no version 1 key is invalid and left byte for byte")
    func unversionedFileIsLeftAlone() throws {
        try Self.expectLeftAlone(Data(#"{"bar":{"height":40}}"#.utf8), reason: "missing version")
    }

    /// Input: a file whose version is 3, which this app does not read. Expected: `.invalid` with the defaults and the
    /// reason that the file is from a newer Touchbara. Why: a newer file is never used and never overwritten, since
    /// the newer app may still need it.
    @Test("a file from a newer version is invalid and left byte for byte")
    func newerFileIsLeftAlone() throws {
        let bytes = Data(#"{"version":3,"bar":{"height":40}}"#.utf8)
        try Self.expectLeftAlone(bytes, reason: "This config file is from a newer Touchbara.")
    }

    /// Loads `bytes` from a config path and checks the outcome: `.invalid` with the defaults and a message that names
    /// the path and `reason`, the bytes unchanged, and no other file beside the config file.
    static func expectLeftAlone(_ bytes: Data, reason: String) throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try bytes.write(to: file)
            let expected = ConfigLoadResult.invalid(
                ConfigDocument.defaults, message: "Config file \(file.path) could not be used: \(reason)")
            #expect(ConfigStore(fileURL: file).load() == expected)
            let written = try Data(contentsOf: file)
            #expect(written == bytes)
            let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(names == ["config.json"])
        }
    }
}
