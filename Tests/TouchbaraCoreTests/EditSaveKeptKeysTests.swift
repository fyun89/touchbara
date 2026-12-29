import Foundation
import Testing

@testable import TouchbaraCore

/// Edit Bar keeps the kept keys of the file it edits, and a save writes the file's valid values
/// with them.
@Suite("Edit Bar keeps a file's kept keys and valid values through a save")
struct EditSaveKeptKeysTests {
    private let fileURL = URL(fileURLWithPath: "/virtual/Touchbara/config.json")
    /// A file with an unknown top-level key and a bad height.
    private static let json = #"{"version":2,"note":"hello","bar":{"height":"tall"}}"#

    /// Input: an edit session on the warned file, with one item removed. Expected: the draft keeps
    /// the file's kept keys and its height of 40. Why: the session holds the whole config, so an
    /// edit of one group does not drop what the file has outside it.
    @Test("an edit session keeps the kept keys and the height through an edit")
    func editKeepsKeptKeys() throws {
        let parsed = try #require(WarningFixtures.parsed(Self.json))
        var session = try #require(
            EditSession(config: parsed.config, layer: ConfigFixtures.functionKeys, barWidth: 1085))
        _ = session.remove("esc")
        #expect(session.isDirty)
        #expect(session.resultingConfig.kept == parsed.config.kept)
        #expect(session.resultingConfig.barHeight == 40)
    }

    /// Input: the same edit, saved over the warned file. Expected: the file is written with the
    /// height of 40, without the bad value, and still with the unknown key, and it reads back with
    /// that key. Why: the save writes valid values and keeps what the file has.
    @Test("saving the edit writes the valid values and the unknown key, and not the bad value")
    func savedEditKeepsKeyAndDropsBadValue() throws {
        let entry = Data(Self.json.utf8)
        let parsed = try #require(WarningFixtures.parsedFile(entry))
        var session = try #require(
            EditSession(config: parsed.config, layer: ConfigFixtures.functionKeys, barWidth: 1085))
        _ = session.remove("esc")
        let files = FakeConfigFiles(files: [fileURL: entry])
        let outcome = EditSave.save(
            draft: session.resultingConfig, loaded: session.original, entryData: entry,
            fileURL: fileURL, access: files)
        #expect(outcome == .written)
        let written = try #require(files.writes.last?.data)
        #expect(written.range(of: Data("tall".utf8)) == nil)
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.kept.topLevel == ["note": .string("hello")])
        #expect(reread.config.barHeight == 40)
    }
}
