import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Why edit mode refuses a config file it cannot use. The tests read real files in a
/// temporary folder with the real DiskConfigFiles, so the reason in the message is ConfigParser's own
/// text for those bytes.
@Suite("Why edit mode refuses an unusable config file")
struct EditConfigEntryUnusableReasonTests {
    /// The bytes of a file that holds nothing: no version key and no version 1 key, so the reader says
    /// that the version is missing.
    private static let noVersionBytes = Data("{}".utf8)

    /// The bytes of a file that names a version above the format version, so the reader says it is newer.
    private static let newerVersionBytes = Data("{\"version\": 99}".utf8)

    /// Input: config.json in the temporary folder holding the bytes {}, read through the real file
    /// access. Expected: an invalid entry whose message names the file and gives the reason "missing
    /// version", and the bytes on disk still equal the bytes that were written. Why: the reader's reason
    /// tells the user what is wrong; dropping it leaves a message that only says the file could not be
    /// used.
    @Test("a file with no version is invalid, and the message says the version is missing")
    func fileWithNoVersionNamesTheMissingVersion() throws {
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "config.json")
            try Self.noVersionBytes.write(to: file)
            let entry = EditConfigEntry.read(fileURL: file, access: DiskConfigFiles())
            let message = try #require(invalidMessage(entry))
            #expect(message.contains(file.path))
            #expect(message.contains("could not be used"))
            #expect(message.contains("missing version"))
            #expect(try Data(contentsOf: file) == Self.noVersionBytes)
        }
    }

    /// Input: config.json in the temporary folder holding {"version": 99}. Expected: an invalid entry
    /// whose message names the file and says the file is from a newer Touchbara, and bytes on disk that
    /// are unchanged. Why: the reader reads the version first, so a newer file is reported as newer, and
    /// the reader's reason tells the user what is wrong instead of only that the file could not be used.
    @Test("a file from a newer version is invalid, and the message says the file is newer")
    func fileFromANewerVersionNamesTheReason() throws {
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "config.json")
            try Self.newerVersionBytes.write(to: file)
            let entry = EditConfigEntry.read(fileURL: file, access: DiskConfigFiles())
            let message = try #require(invalidMessage(entry))
            #expect(message.contains(file.path))
            #expect(message.contains("could not be used"))
            #expect(message.contains("newer"))
            #expect(try Data(contentsOf: file) == Self.newerVersionBytes)
        }
    }

    /// Input: a folder holding a file with no version and a file with a newer version, both read once
    /// through the real file access. Expected: both entries are invalid, the bytes of each file are the
    /// bytes that were written, and the folder holds those two files and nothing else. Why: reading never
    /// writes, renames or backs a file up, so an unusable file stays exactly as the user left it.
    @Test("reading an unusable file changes nothing on disk")
    func readingAnUnusableFileChangesNothingOnDisk() throws {
        try withTemporaryDirectory { folder in
            let noVersion = folder.appending(path: "config.json")
            let newer = folder.appending(path: "newer.json")
            try Self.noVersionBytes.write(to: noVersion)
            try Self.newerVersionBytes.write(to: newer)
            let first = EditConfigEntry.read(fileURL: noVersion, access: DiskConfigFiles())
            let second = EditConfigEntry.read(fileURL: newer, access: DiskConfigFiles())
            #expect(invalidMessage(first) != nil)
            #expect(invalidMessage(second) != nil)
            #expect(try Data(contentsOf: noVersion) == Self.noVersionBytes)
            #expect(try Data(contentsOf: newer) == Self.newerVersionBytes)
            let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            #expect(names.sorted() == ["config.json", "newer.json"])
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
