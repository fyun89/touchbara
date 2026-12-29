import Foundation
import Testing

@testable import TouchbaraCore

@Suite("Config file store")
struct ConfigStoreTests {
    /// The defaults with a 33 point bar, so a save and load round trip has a value that is not the default one.
    static func customConfig() -> ConfigDocument {
        ConfigDocument(barHeight: 33, groups: PrebuiltGroups.all)
    }

    @Test("a missing file is created with the defaults and reported as created")
    func createsDefaultFile() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let store = ConfigStore(fileURL: file)
            #expect(store.load() == .createdDefault(ConfigDocument.defaults))
            let written = try Data(contentsOf: file)
            #expect(ConfigParser.parse(written) == .document(ConfigDocument.defaults))
        }
    }

    @Test("a valid file is loaded and left byte for byte as it was")
    func loadsValidFileUnchanged() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let store = ConfigStore(fileURL: file)
            try store.save(ConfigStoreTests.customConfig())
            let before = try Data(contentsOf: file)
            #expect(store.load() == .loaded(ConfigStoreTests.customConfig()))
            #expect(try Data(contentsOf: file) == before)
        }
    }

    @Test("a file that is not JSON is kept untouched and the defaults are used with a message")
    func invalidJSONKeptUntouched() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data("{ not json".utf8).write(to: file)
            let result = ConfigStore(fileURL: file).load()
            guard case .invalid(let config, let message) = result else {
                Issue.record("expected an invalid result, got \(result)")
                return
            }
            #expect(config == ConfigDocument.defaults)
            #expect(message.contains("config.json"))
            #expect(try Data(contentsOf: file) == Data("{ not json".utf8))
        }
    }

    @Test("a file with an unknown item type is reported with the item problem")
    func invalidItemReported() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let group = ConfigFixtures.group(
                id: "media-keys", name: "Media Keys", items: #"[{"type":"carousel","id":"x"}]"#)
            try Data(#"{"version":2,"groups":[\#(group)]}"#.utf8).write(to: file)
            let result = ConfigStore(fileURL: file).load()
            guard case .invalid(_, let message) = result else {
                Issue.record("expected an invalid result, got \(result)")
                return
            }
            #expect(message.contains("carousel"))
        }
    }

    @Test("saving creates the missing folders above the file")
    func saveCreatesFolders() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "nested/deeper/config.json")
            let store = ConfigStore(fileURL: file)
            try store.save(ConfigDocument.defaults)
            #expect(FileManager.default.fileExists(atPath: file.path))
            #expect(store.load() == .loaded(ConfigDocument.defaults))
        }
    }

    @Test("a save and load round trip keeps every value")
    func saveThenLoad() throws {
        try withTemporaryDirectory { directory in
            let store = ConfigStore(fileURL: directory.appending(path: "config.json"))
            try store.save(ConfigStoreTests.customConfig())
            #expect(store.load() == .loaded(ConfigStoreTests.customConfig()))
        }
    }

    @Test("a location that cannot be written reports the failure instead of hiding it")
    func unwritableLocationReported() throws {
        try withTemporaryDirectory { directory in
            let blocker = directory.appending(path: "blocker")
            try Data("x".utf8).write(to: blocker)
            let store = ConfigStore(fileURL: blocker.appending(path: "config.json"))
            let result = store.load()
            guard case .invalid(let config, let message) = result else {
                Issue.record("expected an invalid result, got \(result)")
                return
            }
            #expect(config == ConfigDocument.defaults)
            #expect(message.contains("Could not write"))
        }
    }

    @Test("save throws when the location cannot be written")
    func saveThrowsWhenUnwritable() throws {
        try withTemporaryDirectory { directory in
            let blocker = directory.appending(path: "blocker")
            try Data("x".utf8).write(to: blocker)
            let store = ConfigStore(fileURL: blocker.appending(path: "config.json"))
            do {
                try store.save(ConfigDocument.defaults)
                Issue.record("save should have thrown")
            } catch {
                // Reaching this block is the expected outcome: the failure is thrown, not hidden.
            }
        }
    }

    @Test("a config path that is a folder is reported as invalid, the defaults are used, and nothing crashes")
    func configPathIsAFolder() throws {
        try withTemporaryDirectory { directory in
            let folder = directory.appending(path: "config.json", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let result = ConfigStore(fileURL: folder).load()
            guard case .invalid(let config, let message) = result else {
                Issue.record("expected an invalid result, got \(result)")
                return
            }
            #expect(config == ConfigDocument.defaults)
            #expect(message.contains("could not be used"))
        }
    }
}
