import Foundation
import Testing

@testable import TouchbaraCore

/// Replacing an old-format config file with the defaults, after the user confirms it.
@Suite("Replacing an old-format config file with the defaults")
struct ConfigReplaceTests {
    typealias Support = ConfigSetAsideSupport

    /// Input: a version 1 file. Expected: `.replaced`, the file holds the defaults byte for byte, and no backup exists.
    /// Why: Replace is the one deliberate destruction of a user file, and it keeps no copy.
    @Test("replace writes the defaults over the old file and keeps no backup")
    func replaceWritesDefaults() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            #expect(ConfigStore(fileURL: config).replaceOldFile() == .replaced)
            #expect(try Support.read(config) == ConfigDocument.defaults.encoded())
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: a config path that is a symbolic link to a version 1 file in another folder. Expected: `.replaced`, the
    /// link keeps its destination, the target holds the defaults, and reading through the link gives the defaults.
    /// Why: a symbolic link stays and its target is the file written.
    @Test("replace through a symbolic link writes the target and keeps the link")
    func replaceKeepsTheLink() throws {
        try withTemporaryDirectory { folder in
            let targetFolder = folder.appending(path: "Documents", directoryHint: .isDirectory)
            let linkFolder = folder.appending(path: "Touchbara", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: targetFolder, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: linkFolder, withIntermediateDirectories: true)
            let target = targetFolder.appending(path: "settings.json")
            try Support.write(Support.simpleOldText, to: target)
            let link = linkFolder.appending(path: "config.json")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
            let destinationBefore = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(ConfigStore(fileURL: link).replaceOldFile() == .replaced)
            let destinationAfter = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(destinationAfter == destinationBefore)
            #expect(try Support.read(target) == ConfigDocument.defaults.encoded())
            #expect(ConfigParser.parse(try Support.read(link)) == .document(ConfigDocument.defaults))
            #expect(try Support.entries(in: targetFolder) == ["settings.json"])
            #expect(try Support.entries(in: linkFolder) == ["config.json"])
        }
    }

    /// Input: a version 2 file at the config path. Expected: `.notOldFormat`, the bytes are unchanged, and nothing is
    /// created. Why: Replace checks the file again, and a file no longer in the old format is never replaced.
    @Test("replace refuses a file that is no longer in the old format, and changes nothing")
    func replaceRefusesVersionTwo() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let saved = try ConfigDocument(barHeight: 33, groups: PrebuiltGroups.all).encoded()
            try saved.write(to: config)
            #expect(ConfigStore(fileURL: config).replaceOldFile() == .notOldFormat)
            #expect(try Support.read(config) == saved)
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: no file at the config path. Expected: `.notOldFormat`, and no file is created. Why: Replace never creates
    /// a file, since a missing file is the first-run case.
    @Test("replace with no file at the path does nothing and creates no file")
    func replaceWithoutFileDoesNothing() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            #expect(ConfigStore(fileURL: config).replaceOldFile() == .notOldFormat)
            let names = try Support.entries(in: folder)
            #expect(names.isEmpty)
        }
    }

    /// Input: a version 1 file, and a write that fails. Expected: `.failed` with a reason that starts "the new file
    /// could not be written: ", no backup URL, and the menu message "Could not replace the old config file: " followed
    /// by the reason and the defaults-and-unchanged ending. The old bytes stay. Why: a failed Replace says why and
    /// leaves the old file unchanged.
    @Test("a failed replace write reports the reason and leaves the old bytes")
    func failedReplaceWriteKeepsTheOldFile() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let writer = ScriptedWriter(failures: [1: FakeError.saveRefused])
            let outcome = ConfigStore(fileURL: config, write: writer.write).replaceOldFile()
            guard case .failed(let failure) = outcome else {
                Issue.record("expected .failed, got \(outcome)")
                return
            }
            #expect(failure.reason.hasPrefix("the new file could not be written: "))
            #expect(failure.oldSettingsAt == nil)
            let ending = ". This run uses the defaults and the file was not changed."
            #expect(failure.message == "Could not replace the old config file: " + failure.reason + ending)
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
        }
    }
}
