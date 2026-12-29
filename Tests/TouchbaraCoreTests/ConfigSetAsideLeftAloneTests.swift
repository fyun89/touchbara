import Foundation
import Testing

@testable import TouchbaraCore

/// The files the set-aside must leave alone: anything that is not a version 1 file, a file that cannot be
/// renamed, an entry already at a backup name, and a file another writer creates at the config path.
@Suite("Config set-aside leaves other files alone")
struct ConfigSetAsideLeftAloneTests {
    typealias Support = ConfigSetAsideSupport

    /// Input: `{}`, which has no version and no version 1 key.
    /// Expected: not applicable; the file is left byte for byte and nothing is renamed.
    /// Why: a file with no version and no version 1 key is unusable, never set aside.
    @Test("an empty object is unusable: left byte for byte, nothing renamed")
    func emptyObjectLeftAlone() throws {
        try Support.expectLeftAlone(Data("{}".utf8))
    }

    /// Input: `{"groups":[{"id":"media-keys","name":"Media","items":[]}]}`, a group list with no version.
    /// Expected: not applicable; left byte for byte.
    /// Why: the groups key rules out the old format, and without a version the file is not version 2 either.
    @Test("a group list with no version is left alone")
    func groupsWithoutVersionLeftAlone() throws {
        let text = #"{"groups":[{"id":"media-keys","name":"Media","items":[]}]}"#
        try Support.expectLeftAlone(Data(text.utf8))
    }

    /// Input: a version 2 document whose `version` was deleted by hand. It has groups, and `unused`, a version 1 key.
    /// Expected: not applicable; left byte for byte.
    /// Why: the groups key rules out the old format, so `unused` does not make this file a version 1 file.
    @Test("a version 2 document whose version was deleted by hand is left alone, even with unused")
    func deletedVersionLeftAlone() throws {
        let text =
            #"{"bar":{"height":40},"groups":[{"id":"media-keys","name":"Media","items":[]}],"unused":[]}"#
        try Support.expectLeftAlone(Data(text.utf8))
    }

    /// Input: `{"version":3,"barHeight":40,"controls":[]}`, a newer file that also has version 1 keys.
    /// Expected: not applicable; left byte for byte; nothing renamed.
    /// Why: a newer version is never used and never overwritten, and the version is read before the keys.
    @Test("a newer version is left byte for byte and nothing is renamed")
    func newerVersionLeftAlone() throws {
        let text = #"{"version":3,"barHeight":40,"controls":[]}"#
        try Support.expectLeftAlone(Data(text.utf8))
    }

    /// Input: `{"version":1,"barHeight":40,"functionKeys":[],"controls":[]}`, which names version 1 explicitly.
    /// Expected: not applicable; left byte for byte.
    /// Why: the old format is a file with no version, so an explicit version 1 is an unknown version.
    @Test("an explicit version 1 is an unknown version, so it is left alone")
    func explicitVersionOneLeftAlone() throws {
        let text = #"{"version":1,"barHeight":40,"functionKeys":[],"controls":[]}"#
        try Support.expectLeftAlone(Data(text.utf8))
    }

    /// Input: `{ not json`, which does not parse.
    /// Expected: not applicable; left byte for byte.
    /// Why: a file that does not parse is kept as the user left it, so the user can fix it.
    @Test("a file that is not JSON is left untouched")
    func brokenJSONLeftAlone() throws {
        try Support.expectLeftAlone(Data("{ not json".utf8))
    }

    /// Input: the version 2 defaults, as `ConfigDocument.defaults.encoded()` writes them.
    /// Expected: not applicable; left byte for byte; nothing renamed.
    /// Why: a version 2 file is the current format, so it is never set aside.
    @Test("a version 2 file is left untouched")
    func versionTwoLeftAlone() throws {
        try Support.expectLeftAlone(try ConfigDocument.defaults.encoded())
    }

    /// Input: no config file at the path.
    /// Expected: not applicable; the set-aside creates no file.
    /// Why: creating the default file when none exists is the store's job, not the set-aside's.
    @Test("a missing config file is not applicable and no file is created")
    func missingFileNotApplicable() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            let result = ConfigSetAside(fileURL: config).run()
            #expect(result == ConfigSetAsideResult.notApplicable)
            #expect(!result.showsMenuNote)
            let names = try Support.entries(in: folder)
            #expect(names.isEmpty)
        }
    }

    /// Input: a folder at the config path.
    /// Expected: not applicable; the folder is still a folder.
    /// Why: the set-aside renames only a file it reads as the old format, so a folder stays where it is.
    @Test("a config path that is a folder is left alone")
    func folderPathLeftAlone() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
            let result = ConfigSetAside(fileURL: config).run()
            #expect(result == ConfigSetAsideResult.notApplicable)
            let attributes = try FileManager.default.attributesOfItem(atPath: config.path)
            #expect(attributes[.type] as? FileAttributeType == .typeDirectory)
        }
    }

    /// Input: a version 1 file in a folder the user cannot write to.
    /// Expected: a failure whose message is the fixed wording of the set-aside failure, with a reason.
    /// The old file keeps its bytes, no backup exists, and no note is due.
    /// Why: a failed rename leaves the old file untouched and says why the defaults are used for this run.
    @Test("a read-only folder makes the rename fail: the old file stays and the failure message is reported")
    func readOnlyFolderFails() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.makeReadOnly(folder)
            // Setup check: the folder must refuse a new file, or this test proves nothing.
            #expect(throws: (any Error).self) {
                try Support.write("probe", to: folder.appending(path: "probe.txt"))
            }
            let result = ConfigSetAside(fileURL: config).run()
            guard let message = Support.failureMessage(result) else { return }
            #expect(message.hasPrefix(Support.failurePrefix))
            #expect(message.hasSuffix(Support.failureSuffix))
            #expect(!Support.failureReason(of: message).isEmpty)
            #expect(!result.showsMenuNote)
            let kept = try Support.read(config)
            #expect(kept == Data(Support.simpleOldText.utf8))
            let names = try Support.entries(in: folder)
            #expect(names == ["config.json"])
        }
    }

    /// Input: a version 1 file, and a dangling symbolic link at config.v1.json.bak (its target is missing).
    /// Expected: the link counts as taken, so the set-aside goes to config.v1-2.json.bak. The link stays a
    /// link with the same destination, and nothing is written through it.
    /// Why: an entry at a backup name is taken, a link included. A check that followed the link would find
    /// no file, then fail the rename on every launch.
    @Test("a dangling link at config.v1.json.bak counts as taken and is left as it is")
    func danglingLinkCountsAsTaken() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let link = folder.appending(path: Support.backupName(1))
            let missing = folder.appending(path: "no-such-file.json")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: missing)
            let destinationBefore = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            let result = ConfigSetAside(fileURL: config).run()
            try Support.expectCompleteSetAside(
                result, backupNamed: Support.backupName(2), in: folder, config: config,
                oldBytes: Data(Support.simpleOldText.utf8))
            let attributes = try FileManager.default.attributesOfItem(atPath: link.path)
            #expect(attributes[.type] as? FileAttributeType == .typeSymbolicLink)
            let destinationAfter = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(destinationAfter == destinationBefore)
        }
    }

    /// Input: a version 1 file, and a write during which another writer creates config.json, the path the
    /// defaults must not replace. The write takes whichever URL the set-aside gives it.
    /// Expected: a failure. The other writer's text is still at config.json, the old file is still in
    /// config.v1.json.bak, and the folder holds no staged file.
    /// Why: a file that appears at the config path after the rename is never replaced.
    @Test("a file another writer creates at the config path is kept, never replaced by the defaults")
    func otherWriterFileIsKept() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let otherText = "written by another writer"
            let writer = Support.otherWriterCreatesConfig(config, text: otherText)
            let result = ConfigSetAside(fileURL: config, write: writer).run()
            #expect(Support.failureMessage(result) != nil)
            #expect(!result.showsMenuNote)
            let kept = try Support.read(config)
            #expect(kept == Data(otherText.utf8))
            let backup = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            let names = try Support.entries(in: folder)
            #expect(names == ["config.json", Support.backupName(1)])
        }
    }

    /// Input: the same race, in which the old file cannot be put back either, because another writer's
    /// file is at the config path and the rename back needs that path.
    /// Expected: a failure whose message opens with the fixed wording and says the old file could not be
    /// put back from config.v1.json.bak. The message ends by naming config.v1.json.bak as where the old
    /// settings are, and it does not say the file was not changed. The old bytes are in that backup, and
    /// the other writer's text is at config.json.
    /// Why: when the old file is not back at its path, the message must say where it is.
    @Test("when the old file cannot be put back, the failure names its backup and the backup keeps its bytes")
    func failedPutBackNamesBackup() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            let otherText = "written by another writer"
            let writer = Support.otherWriterCreatesConfig(config, text: otherText)
            let result = ConfigSetAside(fileURL: config, write: writer).run()
            guard let message = Support.failureMessage(result) else { return }
            #expect(message.hasPrefix(Support.failurePrefix))
            #expect(message.contains("could not be put back from \(Support.backupName(1))"))
            #expect(message.hasSuffix(Support.oldSettingsEnding(backupNamed: Support.backupName(1))))
            #expect(!message.contains("was not changed"))
            let backup = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            let kept = try Support.read(config)
            #expect(kept == Data(otherText.utf8))
        }
    }

    /// Input: a version 1 file, config.v1.json.bak already taken, and a race in which the old file cannot be
    /// put back. The set-aside therefore renames the old file to config.v1-2.json.bak.
    /// Expected: a failure that says the old file could not be put back from config.v1-2.json.bak and ends
    /// by naming that file as where the old settings are. The old bytes are in config.v1-2.json.bak, the
    /// earlier backup keeps its own text, and the other writer's text is at config.json.
    /// Why: the message must name the backup the set-aside really used, not always the first name.
    @Test("with config.v1.json.bak taken, a failed put back names config.v1-2.json.bak")
    func failedPutBackNamesSecondBackup() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            try Support.takeNames([Support.backupName(1)], in: folder)
            let otherText = "written by another writer"
            let writer = Support.otherWriterCreatesConfig(config, text: otherText)
            let result = ConfigSetAside(fileURL: config, write: writer).run()
            let message = try #require(Support.failureMessage(result))
            #expect(message.hasPrefix(Support.failurePrefix))
            #expect(message.contains("could not be put back from \(Support.backupName(2))"))
            #expect(message.hasSuffix(Support.oldSettingsEnding(backupNamed: Support.backupName(2))))
            #expect(!message.contains("was not changed"))
            let backup = try Support.read(folder.appending(path: Support.backupName(2)))
            #expect(backup == Data(Support.simpleOldText.utf8))
            let earlier = try Support.read(folder.appending(path: Support.backupName(1)))
            #expect(earlier == Data("kept \(Support.backupName(1))".utf8))
            let kept = try Support.read(config)
            #expect(kept == Data(otherText.utf8))
        }
    }

    /// Input: the sanitized fixture text.
    /// Expected: it holds no home folder path, no file URL and no `~/` shorthand.
    /// Why: the fixture is checked into the repository, so a personal path must never come back into it.
    @Test("the sanitized fixture holds no home folder path or file URL")
    func fixtureHoldsNoPersonalPath() {
        let text = ConfigSetAsideFixture.oldFormatText
        #expect(!text.contains("/Users/"))
        #expect(!text.contains("/home/"))
        #expect(!text.contains("file:"))
        #expect(!text.contains("~/"))
    }
}
