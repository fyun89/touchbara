import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Edit mode and a config file in the old format. Edit Bar reads the file at start, and never
/// touches it: an old-format file turns Edit Bar off, and the app sets it aside when it starts.
@Suite("Edit mode and a file in the old format")
struct EditConfigEntryOldFormatTests {
    /// The bytes of a version 1 file: no version key, no groups key, and a version 1 key, `functionKeys`.
    private static let oldFormatBytes = Data("{\"functionKeys\": [], \"controls\": []}".utf8)

    @Test("an old-format file is invalid, and the message names the file and says the format")
    func oldFormatFileIsInvalid() throws {
        // Input: config.json in the temporary folder holds the version 1 bytes.
        // Expected: an invalid entry, and a message naming the file and saying "old format".
        // Why: Edit Bar cannot read a version 1 file, so the user learns why Edit Bar is off.
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "config.json")
            try Self.oldFormatBytes.write(to: file)
            let entry = EditConfigEntry.read(fileURL: file, access: DiskConfigFiles())
            let message = try #require(invalidMessage(entry))
            #expect(message.contains(file.path))
            #expect(message.contains("old format"))
        }
    }

    @Test("reading an old-format file changes nothing on disk, and leaves no backup behind")
    func oldFormatReadChangesNothingOnDisk() throws {
        // Input: the same version 1 file, read once.
        // Expected: the bytes on disk are the bytes that were written, and one entry in the folder.
        // Why: a read creates, renames and writes nothing, so no backup appears and no edit is lost.
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "config.json")
            try Self.oldFormatBytes.write(to: file)
            _ = EditConfigEntry.read(fileURL: file, access: DiskConfigFiles())
            #expect(try Data(contentsOf: file) == Self.oldFormatBytes)
            let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            #expect(names == ["config.json"])
        }
    }

    @Test("a missing file is reported as missing, and reading it creates nothing")
    func missingFileIsStillMissing() throws {
        // Input: a path in the temporary folder that was never written.
        // Expected: a missing entry, and an empty folder after the read.
        // Why: a missing file means a save creates it, and a read creates nothing, so Edit Bar
        // starts from the config in memory.
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "config.json")
            #expect(EditConfigEntry.read(fileURL: file, access: DiskConfigFiles()) == .missing)
            let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            #expect(names.isEmpty)
        }
    }

    @Test("a version 2 file loads with the bytes it was read from")
    func versionTwoFileLoads() throws {
        // Input: config.json holds the bytes `ConfigDocument.defaults.encoded()` gives.
        // Expected: a loaded entry with the defaults and the same bytes as `entryData`.
        // Why: the loaded document is what Edit Bar starts from, and a save checks the file against
        // `entryData` before it writes.
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "config.json")
            let data = try ConfigDocument.defaults.encoded()
            try data.write(to: file)
            let entry = EditConfigEntry.read(fileURL: file, access: DiskConfigFiles())
            #expect(entry == .loaded(ConfigDocument.defaults, entryData: data))
        }
    }

    /// The message of an invalid entry, or nil for any other entry.
    private func invalidMessage(_ entry: EditConfigEntry) -> String? {
        if case .invalid(let message) = entry {
            return message
        }
        return nil
    }
}
