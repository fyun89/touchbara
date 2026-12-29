import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("Reading the config file when edit mode starts")
struct EditConfigEntryTests {
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    @Test("no file is reported as missing, so a save creates it")
    func noFileIsMissing() {
        let access = MemoryConfigFiles()
        #expect(EditConfigEntry.read(fileURL: Self.file, access: access) == .missing)
    }

    @Test("a valid file loads with the bytes it was read from")
    func validFileLoads() throws {
        let data = try ConfigDocument.defaults.encoded()
        let access = MemoryConfigFiles(data: data)
        let entry = EditConfigEntry.read(fileURL: Self.file, access: access)
        #expect(entry == .loaded(ConfigDocument.defaults, entryData: data))
    }

    @Test("items removed and kept in unused load with the rest of the file")
    func unusedItemsLoad() throws {
        let kept = BarItem(id: "mine", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Mine")
        let config = ConfigDocument(barHeight: 40, groups: PrebuiltGroups.all, unused: [kept])
        let data = try config.encoded()
        let entry = EditConfigEntry.read(fileURL: Self.file, access: MemoryConfigFiles(data: data))
        #expect(entry == .loaded(config, entryData: data))
    }

    @Test("a file that is not JSON is invalid, and the message names the file")
    func notJSONIsInvalid() throws {
        let entry = EditConfigEntry.read(
            fileURL: Self.file, access: MemoryConfigFiles(data: Data("not json".utf8)))
        let message = try #require(invalidMessage(entry))
        #expect(message.contains(Self.file.path))
        #expect(message.contains("could not be used"))
    }

    @Test("a file that cannot be read is invalid, so Edit Bar stays off")
    func unreadableFileIsInvalid() throws {
        let access = MemoryConfigFiles(readError: ReadRefused())
        let message = try #require(invalidMessage(EditConfigEntry.read(fileURL: Self.file, access: access)))
        #expect(message.contains("could not be read"))
    }

    /// The message of an invalid entry, or nil for any other entry.
    private func invalidMessage(_ entry: EditConfigEntry) -> String? {
        if case .invalid(let message) = entry {
            return message
        }
        return nil
    }
}

/// The error that a read raises when a test makes reads fail.
private struct ReadRefused: Error {}

/// An in-memory config file. A read returns `data`, or throws `readError` when one is set. Writes are not kept.
private final class MemoryConfigFiles: ConfigFileAccess, @unchecked Sendable {
    let data: Data?
    let readError: Error?

    init(data: Data? = nil, readError: Error? = nil) {
        self.data = data
        self.readError = readError
    }

    func read(_ url: URL) throws -> Data? {
        if let readError {
            throw readError
        }
        return data
    }

    func write(_ data: Data, to url: URL) throws {}
}
