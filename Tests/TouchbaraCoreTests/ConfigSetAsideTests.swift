import Foundation
import Testing

@testable import TouchbaraCore

/// The set-aside of an old-format file: the file is renamed to a backup and the version 2 defaults take its place.
@Suite("Config set-aside of an old-format file")
struct ConfigSetAsideTests {
    typealias Support = ConfigSetAsideSupport

    /// Input: a version 1 file, `{"barHeight":40,"functionKeys":[],"controls":[]}`, with no backup yet.
    /// Expected: a set-aside to config.v1.json.bak, a backup holding the old bytes, and a due one-time note.
    /// Why: the old file is kept as a backup and never read as version 2, and one menu note is due.
    @Test("a version 1 file is renamed to config.v1.json.bak and its bytes are kept as the backup")
    func renamesOldFormatFile() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(1), in: folder, config: config,
                oldBytes: Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: the same version 1 file. Expected: the config path holds exactly the bytes that
    /// `ConfigDocument.defaults.encoded()` gives, and `ConfigParser` reads them back as `ConfigDocument.defaults`.
    /// Why: the defaults go through the one writer and the one reader, so the app reads back what it wrote.
    @Test("the file written in place of the old one is the version 2 defaults, byte for byte")
    func writesDefaultsByteForByte() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            _ = ConfigSetAside(fileURL: config).run()
            let written = try Support.read(config)
            #expect(ConfigParser.parse(written) == .document(ConfigDocument.defaults))
            let defaultsBytes = try ConfigDocument.defaults.encoded()
            #expect(written == defaultsBytes)
        }
    }

    /// Input: a version 1 file, and config.v1.json.bak already taken by a backup with other text.
    /// Expected: the set-aside goes to config.v1-2.json.bak, and the existing backup keeps its text.
    /// Why: a backup is never overwritten, and the next free name up to 99 is used.
    @Test("with config.v1.json.bak taken, the backup goes to config.v1-2.json.bak and the old backup stays")
    func skipsTakenFirstName() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.takeNames([Support.backupName(1)], in: folder)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(2), in: folder, config: config,
                oldBytes: Data(Support.simpleOldText.utf8))
            let existing = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(existing == Data("kept \(Support.backupName(1))".utf8))
        }
    }

    /// Input: a version 1 file, with config.v1.json.bak and config.v1-2.json.bak taken.
    /// Expected: the set-aside goes to config.v1-3.json.bak.
    /// Why: the search counts up one number at a time from the first name and stops at the first free one.
    @Test("with the first two names taken, the backup goes to config.v1-3.json.bak")
    func skipsTwoTakenNames() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.takeNames([Support.backupName(1), Support.backupName(2)], in: folder)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(3), in: folder, config: config,
                oldBytes: Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: a version 1 file, with config.v1.json.bak and config.v1-3.json.bak taken and config.v1-2.json.bak free.
    /// Expected: the set-aside goes to config.v1-2.json.bak, the lowest free name.
    /// Why: "next free" means the lowest number not taken, so a gap is filled before a higher name is used.
    @Test("the lowest free name is used when a gap is left")
    func usesLowestFreeName() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.takeNames([Support.backupName(1), Support.backupName(3)], in: folder)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(2), in: folder, config: config,
                oldBytes: Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: a version 1 file, with config.v1.json.bak through config.v1-98.json.bak taken.
    /// Expected: the set-aside goes to config.v1-99.json.bak, the last allowed name.
    /// Why: the range of names runs to 99 and no further.
    @Test("with config.v1.json.bak to config.v1-98.json.bak taken, config.v1-99.json.bak is used")
    func usesLastName() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.takeNames((1...98).map(Support.backupName), in: folder)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(99), in: folder, config: config,
                oldBytes: Data(Support.simpleOldText.utf8))
        }
    }

    /// Input: a version 1 file, with all 99 backup names taken (config.v1.json.bak, then config.v1-2.json.bak up to
    /// config.v1-99.json.bak). Expected: a failure whose message names config.v1-99.json.bak, the old file keeps its
    /// bytes, no note is due, and each of the 99 existing files keeps its own text.
    /// Why: when no name is free the set-aside stops and says why, and no backup is ever overwritten.
    @Test("with all 99 names taken the set-aside fails, the old file stays and no backup is overwritten")
    func failsWhenAllNamesTaken() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let names = (1...99).map(Support.backupName)
            try Support.takeNames(names, in: folder)
            let result = ConfigSetAside(fileURL: config).run()
            guard let message = Support.failureMessage(result) else { return }
            #expect(message.contains("config.v1-99.json.bak"))
            #expect(!result.showsMenuNote)
            let kept = try Support.read(config)
            #expect(kept == Data(Support.simpleOldText.utf8))
            for name in names {
                let text = try Support.read(folder.appending(path: name))
                #expect(text == Data("kept \(name)".utf8))
            }
        }
    }

    /// Input: a version 1 file, and a folder named config.v1.json.bak.
    /// Expected: the folder counts as taken, so the set-aside goes to config.v1-2.json.bak, and the folder stays.
    /// Why: a backup name is taken by anything that exists, so a rename never replaces another entry.
    @Test("a folder named config.v1.json.bak counts as taken and is not replaced")
    func folderNameCountsAsTaken() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let blocking = folder.appending(path: Support.backupName(1), directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: blocking, withIntermediateDirectories: true)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(2), in: folder, config: config,
                oldBytes: Data(Support.simpleOldText.utf8))
            let attributes = try FileManager.default.attributesOfItem(atPath: blocking.path)
            #expect(attributes[.type] as? FileAttributeType == .typeDirectory)
        }
    }

    /// Input: a version 1 file set aside once, then the same config path run again.
    /// Expected: the second run finds version 2 and does nothing. Its result is not applicable, the first backup keeps
    /// the old bytes, and no second backup appears.
    /// Why: two launches in a row must not lose the first set-aside.
    @Test("two launches in a row keep the first set-aside")
    func twoLaunchesKeepFirstSetAside() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let first = ConfigSetAside(fileURL: config).run()
            Support.expectSetAside(first, backupNamed: Support.backupName(1), in: folder)
            let second = ConfigSetAside(fileURL: config).run()
            #expect(second == ConfigSetAsideResult.notApplicable)
            #expect(!second.showsMenuNote)
            let backup = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            #expect(!Support.exists(folder.appending(path: Support.backupName(2))))
        }
    }

    /// Input: `{"barHeight":40,"functionKeys":"broken","controls":5}`, a version 1 file whose layers do not parse.
    /// Expected: set aside as config.v1.json.bak with its bytes kept.
    /// Why: the old format is found from its keys alone, so the set-aside never needs the layers to parse.
    @Test("a version 1 file whose layers are also broken is still set aside, found from its keys")
    func brokenLayersStillSetAside() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let brokenText = #"{"barHeight":40,"functionKeys":"broken","controls":5}"#
            try Support.write(brokenText, to: config)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(1), in: folder, config: config,
                oldBytes: Data(brokenText.utf8))
        }
    }

    /// Input: a file with no version whose only version 1 key is `unused`, holding one item.
    /// Expected: set aside as config.v1.json.bak.
    /// Why: `unused` is a version 1 key, so a file that has only that key is the old format.
    @Test("a version 1 file whose only version 1 key is unused is set aside")
    func unusedOnlyIsSetAside() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let unusedText = #"{"unused":[{"id":"clock","title":"Clock","type":"button","width":64}]}"#
            try Support.write(unusedText, to: config)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(1), in: folder, config: config,
                oldBytes: Data(unusedText.utf8))
        }
    }

    /// Input: a config path that is a symbolic link to a version 1 file in another folder.
    /// Expected: the file the link points to is set aside, so the backup sits beside that file and not beside the link.
    /// The link keeps the same destination, and reading through it gives the version 2 defaults.
    /// Why: the resolved target holds the settings, and the link must keep pointing to it.
    @Test("a symlinked config has its target set aside, keeps its link and reads the defaults")
    func symlinkedConfigIsSetAside() throws {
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

            let result = ConfigSetAside(fileURL: link).run()
            Support.expectSetAside(result, backupNamed: Support.backupName(1), in: targetFolder)
            #expect(!Support.exists(linkFolder.appending(path: Support.backupName(1))))
            let backup = try Support.read(targetFolder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            let destinationAfter = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(destinationAfter == destinationBefore)
            let readThroughLink = try Support.read(link)
            #expect(ConfigParser.parse(readThroughLink) == .document(ConfigDocument.defaults))
            #expect(result.showsMenuNote)
        }
    }

    /// Input: a version 1 file, set aside once, then the same path run again.
    /// Expected: the note is due after the first run and not after the second, which finds version 2.
    /// Why: the one-time note is due only after a successful set-aside, and it lasts until the next save.
    @Test("the one-time menu note is due only after a successful set-aside")
    func menuNoteOnlyAfterSetAside() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let first = ConfigSetAside(fileURL: config).run()
            #expect(first.showsMenuNote)
            let second = ConfigSetAside(fileURL: config).run()
            #expect(!second.showsMenuNote)
        }
    }

    /// Input: the sanitized old-format fixture, copied byte for byte into a fresh folder.
    /// Expected: it is found to be the old format, set aside to config.v1.json.bak with its bytes kept, and the config
    /// path then holds the defaults.
    /// Why: the rule exists for the real file. This copy stands in for it, so no test reads the real
    /// config folder.
    @Test("the sanitized old-format fixture is set aside correctly")
    func fixtureIsSetAside() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let fixture = Data(ConfigSetAsideFixture.oldFormatText.utf8)
            try fixture.write(to: config)
            #expect(ConfigParser.parse(fixture) == .oldFormat)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(1), in: folder, config: config, oldBytes: fixture)
        }
    }

    /// Input: a version 1 file, and a write that throws after the old file was renamed to config.v1.json.bak.
    /// Expected: a failure with the set-aside failure message, the old file back at its path with its
    /// original bytes, no backup left behind, and ConfigParser still reads the file as the old format.
    /// Why: when the new file cannot be written, the old settings must come back whole, with no backup left.
    @Test("a failed write after the rename puts the old file back byte for byte and leaves no backup")
    func failedWriteRestoresOldFile() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let failingWrite: (Data, URL) throws -> Void = { _, _ in throw CocoaError(.fileWriteUnknown) }
            let result = ConfigSetAside(fileURL: config, write: failingWrite).run()
            guard let message = Support.failureMessage(result) else { return }
            #expect(message.hasPrefix(Support.failurePrefix))
            #expect(message.hasSuffix(Support.failureSuffix))
            #expect(!result.showsMenuNote)
            let kept = try Support.read(config)
            #expect(kept == Data(Support.simpleOldText.utf8))
            #expect(ConfigParser.parse(kept) == .oldFormat)
            #expect(!Support.exists(folder.appending(path: Support.backupName(1))))
            let names = try Support.entries(in: folder)
            #expect(names == ["config.json"])
        }
    }
}
