import Foundation
import Testing

@testable import TouchbaraCore

/// Helpers for the set-aside tests. Each test works in its own folder under the system temporary directory, so no test
/// sees another test's files. Nothing here reads or writes the real config folder.
enum ConfigSetAsideSupport {
    /// The fixed start and end of the failure message. The reason goes between them.
    static let failurePrefix = "Could not set the old config file aside: "
    static let failureSuffix = ". This run uses the defaults and the file was not changed."

    /// A version 1 file whose layers parse. Used where a test is about names and not about content.
    static let simpleOldText = #"{"barHeight":40,"functionKeys":[],"controls":[]}"#

    /// The first backup name is config.v1.json.bak. The others are config.v1-2.json.bak up to config.v1-99.json.bak.
    static func backupName(_ number: Int) -> String {
        number == 1 ? "config.v1.json.bak" : "config.v1-\(number).json.bak"
    }

    static func write(_ text: String, to url: URL) throws {
        try Data(text.utf8).write(to: url)
    }

    static func read(_ url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    static func makeReadOnly(_ folder: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
    }

    /// The names in `folder`, sorted. A test compares them to see whether anything was renamed or created.
    static func entries(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }

    static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// Creates a file for each name, holding its own text, so that a test can see whether a backup was overwritten.
    static func takeNames(_ names: [String], in folder: URL) throws {
        for name in names {
            try write("kept \(name)", to: folder.appending(path: name))
        }
    }

    /// Checks that `result` is a set-aside whose backup is `name` in `folder`. Both paths are resolved the same way.
    static func expectSetAside(_ result: ConfigSetAsideResult, backupNamed name: String, in folder: URL) {
        guard case .setAside(let backup) = result else {
            Issue.record("expected a set-aside, got \(result)")
            return
        }
        let expected = folder.appending(path: name)
        #expect(backup.resolvingSymlinksInPath().path == expected.resolvingSymlinksInPath().path)
    }

    /// Checks a complete successful set-aside: the backup named `name` holds `oldBytes`, the config path holds the
    /// version 2 defaults, and the one-time note is due.
    static func expectCompleteSetAside(
        _ result: ConfigSetAsideResult, backupNamed name: String, in folder: URL, config: URL, oldBytes: Data
    ) throws {
        expectSetAside(result, backupNamed: name, in: folder)
        let backup = try read(folder.appending(path: name))
        #expect(backup == oldBytes)
        let written = try read(config)
        #expect(ConfigParser.parse(written) == .document(ConfigDocument.defaults))
        #expect(result.showsMenuNote)
    }

    /// The message of a failed result. Records an issue and returns nil when the result is not a failure.
    static func failureMessage(_ result: ConfigSetAsideResult) -> String? {
        guard case .failed(let message) = result else {
            Issue.record("expected a failure, got \(result)")
            return nil
        }
        return message
    }

    /// The reason inside the failure message, or an empty string when the message is not of the fixed form.
    static func failureReason(of message: String) -> String {
        guard message.hasPrefix(failurePrefix), message.hasSuffix(failureSuffix) else { return "" }
        return String(message.dropFirst(failurePrefix.count).dropLast(failureSuffix.count))
    }

    /// The fixed end of the message when the old file could not be put back. It names the backup where the
    /// old settings are, and it does not say the file was not changed.
    static func oldSettingsEnding(backupNamed name: String) -> String {
        ". Your old settings are in \(name). This run uses the defaults."
    }

    /// Runs the set-aside on `bytes` in a fresh folder and checks that nothing changed: the result is not applicable,
    /// the file keeps its bytes, the note is not due, and the folder holds only the file.
    static func expectLeftAlone(_ bytes: Data) throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try bytes.write(to: config)
            let result = ConfigSetAside(fileURL: config).run()
            #expect(result == ConfigSetAsideResult.notApplicable)
            #expect(!result.showsMenuNote)
            let kept = try read(config)
            #expect(kept == bytes)
            let names = try entries(in: folder)
            #expect(names == ["config.json"])
        }
    }

    /// A write for the race in which another writer creates a file at the config path during the write. The
    /// other writer's text lands first, then the defaults go to the URL the set-aside gives, with the atomic
    /// write the app uses. A set-aside that writes to the config path itself replaces that text.
    static func otherWriterCreatesConfig(_ config: URL, text: String) -> (Data, URL) throws -> Void {
        { data, destination in
            try write(text, to: config)
            try data.write(to: destination, options: .atomic)
        }
    }
}
