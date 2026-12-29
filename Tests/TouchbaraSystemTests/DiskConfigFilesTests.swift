import Foundation
import Testing

@testable import TouchbaraSystem

@Suite("Disk access to the config file")
struct DiskConfigFilesTests {
    @Test("a missing file reads as nil, not as an error")
    func missingFileReadsAsNil() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let read = try DiskConfigFiles().read(file)
            #expect(read == nil)
        }
    }

    @Test("a file in a folder that does not exist reads as nil")
    func missingFolderReadsAsNil() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "absent/config.json")
            let read = try DiskConfigFiles().read(file)
            #expect(read == nil)
        }
    }

    @Test("bytes that were written read back unchanged")
    func writeThenRead() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let bytes = Data("{\"barHeight\":40}".utf8)
            try DiskConfigFiles().write(bytes, to: file)
            let read = try DiskConfigFiles().read(file)
            #expect(read == bytes)
        }
    }

    @Test("a write creates the folder above the file")
    func writeCreatesFolder() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "Touchbara/config.json")
            try DiskConfigFiles().write(Data("{}".utf8), to: file)
            #expect(FileManager.default.fileExists(atPath: file.path))
        }
    }

    @Test("a second write replaces the bytes and leaves no other file behind")
    func writeReplacesWholeFile() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try DiskConfigFiles().write(Data("old".utf8), to: file)
            try DiskConfigFiles().write(Data("new".utf8), to: file)
            let read = try DiskConfigFiles().read(file)
            #expect(read == Data("new".utf8))
            let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(names == ["config.json"])
        }
    }

    @Test("a path that cannot be read throws, so it is never taken for a missing file")
    func unreadablePathThrows() throws {
        try withTemporaryDirectory { directory in
            // A folder sits at the file's path: reading it is an error, not an absent file.
            let folder = directory.appending(path: "config.json", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            #expect(throws: (any Error).self) {
                try DiskConfigFiles().read(folder)
            }
        }
    }

    @Test("a write that cannot create its folder throws")
    func unwritablePathThrows() throws {
        try withTemporaryDirectory { directory in
            // A plain file sits where the folder should be, so the folder cannot be made.
            let blocker = directory.appending(path: "Touchbara")
            try Data().write(to: blocker)
            let file = blocker.appending(path: "config.json")
            #expect(throws: (any Error).self) {
                try DiskConfigFiles().write(Data("{}".utf8), to: file)
            }
        }
    }
}
