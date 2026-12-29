import Foundation
import Testing

@testable import TouchbaraSystem

/// The Herdr keys file, read as text from a home folder. Each test uses its own temporary home folder, so
/// no test reads the user's own keys file, and each test removes its folder when it ends.
@Suite("Herdr keys file")
struct HerdrKeysFileTests {
    /// Makes an empty home folder with a unique name under the temporary folder.
    private static func makeHome() throws -> URL {
        let home = FileManager.default.temporaryDirectory.appending(
            path: "HerdrKeysFileTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        return home
    }

    /// The path of the keys file inside a home folder: `.config/herdr-app/keys.json`.
    private static func keysURL(in home: URL) -> URL {
        home.appending(path: ".config/herdr-app/keys.json")
    }

    /// Creates the folder that holds the keys file, so a test can put a file, a folder or a link at its path.
    private static func makeKeysFolder(in home: URL) throws {
        try FileManager.default.createDirectory(
            at: keysURL(in: home).deletingLastPathComponent(), withIntermediateDirectories: true)
    }

    /// Input: a home folder with no keys file. Expected: nil. Why: a missing file is not an error; the lookup
    /// then keeps the command Herdr ships.
    @Test("a missing keys file gives nil")
    func missingFileGivesNil() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        #expect(HerdrKeysFile(homeDirectory: home).text() == nil)
    }

    /// Input: a keys file whose content is one line of JSON. Expected: the text of the file, unchanged. Why:
    /// the file is read as it is, and the lookup then reads its JSON.
    @Test("a regular keys file gives its text")
    func regularFileGivesItsText() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try Self.makeKeysFolder(in: home)
        let text = #"{"global":{"cmd-d":"pane.split:down"}}"#
        try Data(text.utf8).write(to: Self.keysURL(in: home))
        #expect(HerdrKeysFile(homeDirectory: home).text() == text)
    }

    /// Input: a keys file of exactly 1 MB, then the same file with one more byte. Expected: the first gives
    /// its text and the second gives nil. Why: the limit is 1 MB, which is 1,048,576 bytes; a file of that
    /// size is read and a file one byte larger is refused.
    @Test("a keys file at the 1 MB limit is read, and one byte more is refused")
    func sizeLimitIsExactlyOneMegabyte() throws {
        #expect(HerdrKeysFile.sizeLimit == 1_048_576)
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try Self.makeKeysFolder(in: home)
        let url = Self.keysURL(in: home)
        try Data(repeating: UInt8(ascii: "a"), count: HerdrKeysFile.sizeLimit).write(to: url)
        #expect(HerdrKeysFile(homeDirectory: home).text()?.utf8.count == HerdrKeysFile.sizeLimit)
        try Data(repeating: UInt8(ascii: "a"), count: HerdrKeysFile.sizeLimit + 1).write(to: url)
        #expect(HerdrKeysFile(homeDirectory: home).text() == nil)
    }

    /// Input: a link at the keys file's path that points to a file elsewhere in the home folder. Expected:
    /// the text of the file it points to. Why: a user who keeps the keys file behind a link still gets the
    /// real file's text.
    @Test("a link to the keys file is followed")
    func linkIsFollowed() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try Self.makeKeysFolder(in: home)
        let target = home.appending(path: "elsewhere-keys.json")
        let text = #"{"global":{}}"#
        try Data(text.utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: Self.keysURL(in: home), withDestinationURL: target)
        #expect(HerdrKeysFile(homeDirectory: home).text() == text)
    }

    /// Input: a link at the keys file's path to a file that does not exist. Expected: nil. Why: a link that
    /// reaches nothing is a missing file, so the lookup keeps the shipped command.
    @Test("a link to nothing gives nil")
    func danglingLinkGivesNil() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try Self.makeKeysFolder(in: home)
        let missing = home.appending(path: "no-such-keys.json")
        try FileManager.default.createSymbolicLink(at: Self.keysURL(in: home), withDestinationURL: missing)
        #expect(HerdrKeysFile(homeDirectory: home).text() == nil)
    }

    /// Input: a folder at the keys file's path. Expected: nil. Why: a folder is not a file to read, so the
    /// read stops at the type check and never reports an error.
    @Test("a folder at the keys file's path gives nil")
    func folderGivesNil() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: Self.keysURL(in: home), withIntermediateDirectories: true)
        #expect(HerdrKeysFile(homeDirectory: home).text() == nil)
    }

    /// Input: a named pipe at the keys file's path, with no writer. Expected: nil, and the read returns at
    /// once. Why: a plain open of a pipe waits until something writes to it, so the file must be checked
    /// before it is read.
    @Test("a named pipe at the keys file's path gives nil without blocking")
    func namedPipeGivesNilWithoutBlocking() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try Self.makeKeysFolder(in: home)
        #expect(mkfifo(Self.keysURL(in: home).path(percentEncoded: false), 0o600) == 0)
        #expect(HerdrKeysFile(homeDirectory: home).text() == nil)
    }

    /// Input: a keys file whose bytes are not UTF-8. Expected: nil. Why: the lookup reads text, so bytes
    /// that cannot be decoded are unreadable and the shipped command applies.
    @Test("a keys file that is not UTF-8 gives nil")
    func notUTF8GivesNil() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try Self.makeKeysFolder(in: home)
        try Data([0xFF, 0xFE, 0xFD]).write(to: Self.keysURL(in: home))
        #expect(HerdrKeysFile(homeDirectory: home).text() == nil)
    }

    /// Input: a home folder with no keys file, read once; then a keys file, read once, with its bytes and its
    /// modification date taken before and after the read. Expected: the missing file and its folder are still
    /// missing after the read, and the file's bytes and modification date are unchanged. Why: the type only
    /// reads, so a read never creates, writes or moves a file.
    @Test("a read never creates the keys file or changes it")
    func readNeverCreatesOrChanges() throws {
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        _ = HerdrKeysFile(homeDirectory: home).text()
        #expect(
            !FileManager.default.fileExists(
                atPath: home.appending(path: ".config").path(percentEncoded: false)))
        try Self.makeKeysFolder(in: home)
        let url = Self.keysURL(in: home)
        let original = Data(#"{"global":{}}"#.utf8)
        try original.write(to: url)
        let before = try modificationDate(of: url)
        _ = HerdrKeysFile(homeDirectory: home).text()
        #expect(try Data(contentsOf: url) == original)
        #expect(try modificationDate(of: url) == before)
    }

    /// The modification date of the file at `url`.
    private func modificationDate(of url: URL) throws -> Date? {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return attributes[.modificationDate] as? Date
    }
}
