import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Edit Bar starts on a file that has warnings. Such a file is usable, so Edit Bar and Appearance
/// stay enabled, and the warnings come along with the file.
@Suite("Reading a file with warnings when edit mode starts")
struct EditConfigEntryWarningsTests {
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// Input: a file with a bad height and an unknown top-level key. Expected: Edit Bar loads it as
    /// a usable file, with the default height, its two warnings, and the file's own bytes for a
    /// save to check against. Why: a warned file is usable, so Edit Bar is not disabled.
    @Test("a file with a bad value loads for Edit Bar and is not invalid")
    func warnedFileLoadsForEditBar() throws {
        let data = Data(#"{"version":2,"note":"hello","bar":{"height":"tall"}}"#.utf8)
        let access = WarningsConfigFiles(data: data)
        let entry = EditConfigEntry.read(fileURL: Self.file, access: access)
        guard case .loadedWithWarnings(let parsed, let entryData) = entry else {
            Issue.record("expected a usable file with warnings, got \(entry)")
            return
        }
        #expect(parsed.config.barHeight == 40)
        #expect(parsed.warnings.count == 2)
        #expect(entryData == data)
    }

    /// Input: the same file. Expected: its unknown top-level key is in the document that Edit Bar
    /// starts on, so a save writes it back. Why: a kept key reaches Edit Bar with the file.
    @Test("the kept key of a warned file reaches Edit Bar")
    func keptKeyReachesEditBar() throws {
        let data = Data(#"{"version":2,"note":"hello","bar":{"height":"tall"}}"#.utf8)
        let access = WarningsConfigFiles(data: data)
        let entry = EditConfigEntry.read(fileURL: Self.file, access: access)
        guard case .loadedWithWarnings(let parsed, _) = entry else {
            Issue.record("expected a usable file with warnings, got \(entry)")
            return
        }
        #expect(parsed.config.kept.topLevel == ["note": .string("hello")])
    }

    /// Input: a file whose only item has an unknown type. Expected: Edit Bar stays off, and the
    /// message names the file and gives the reason. Why: a structural error still disables Edit
    /// Bar, as it does today.
    @Test("a structural error still disables Edit Bar, and the message gives the reason")
    func structuralErrorStillDisablesEditBar() throws {
        let item = #"{"type":"gizmo","id":"x"}"#
        let json = #"{"version":2,"groups":[{"id":"coding","name":"Coding","items":[\#(item)]}]}"#
        let access = WarningsConfigFiles(data: Data(json.utf8))
        let entry = EditConfigEntry.read(fileURL: Self.file, access: access)
        guard case .invalid(let message) = entry else {
            Issue.record("expected an invalid file, got \(entry)")
            return
        }
        #expect(message.contains("could not be used"))
        #expect(message.contains("unknown item type 'gizmo'"))
    }
}

/// An in-memory config file that reads `data` and keeps no writes.
private final class WarningsConfigFiles: ConfigFileAccess {
    let data: Data?

    init(data: Data?) {
        self.data = data
    }

    func read(_ url: URL) throws -> Data? {
        data
    }

    func write(_ data: Data, to url: URL) throws {}
}
