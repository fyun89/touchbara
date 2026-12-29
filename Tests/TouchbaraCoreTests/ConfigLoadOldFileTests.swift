import Foundation
import Testing

@testable import TouchbaraCore

/// Loading an old-format config file reports it and changes nothing.
@Suite("Loading an old-format config file reports it and changes nothing")
struct ConfigLoadOldFileTests {
    typealias Support = ConfigSetAsideSupport

    /// Input: a version 1 file at the config path. Expected: load reports `.oldFileFound`, the bytes are unchanged,
    /// and the folder holds only config.json. Why: the load renames nothing before the user is asked.
    @Test("load reports an old file and leaves its bytes and the folder as they were")
    func loadTouchesNothing() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Support.write(Support.simpleOldText, to: config)
            #expect(ConfigStore(fileURL: config).load() == .oldFileFound)
            #expect(try Support.read(config) == Data(Support.simpleOldText.utf8))
            #expect(try Support.entries(in: folder) == ["config.json"])
        }
    }

    /// Input: a config path that is a symbolic link to a version 1 file in another folder. Expected: `.oldFileFound`,
    /// the link keeps its destination, and the target keeps its bytes with no backup beside either. Why: a load
    /// through a link changes neither the link nor its target.
    @Test("load reports an old file behind a link and changes neither the link nor its target")
    func loadTouchesNothingThroughTheLink() throws {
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
            #expect(ConfigStore(fileURL: link).load() == .oldFileFound)
            let destinationAfter = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(destinationAfter == destinationBefore)
            #expect(try Support.read(target) == Data(Support.simpleOldText.utf8))
            #expect(try Support.entries(in: targetFolder) == ["settings.json"])
            #expect(try Support.entries(in: linkFolder) == ["config.json"])
        }
    }
}
