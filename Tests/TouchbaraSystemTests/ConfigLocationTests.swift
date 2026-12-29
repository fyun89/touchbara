import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("The config file that edit mode edits")
struct ConfigLocationTests {
    private let entry = Data("the entry bytes".utf8)

    /// Makes a folder with `real.json` and `config.json`, a symbolic link to it. The folder is removed afterwards.
    private func withLinkedConfig(_ body: (_ real: URL, _ link: URL, _ folder: URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let real = folder.appendingPathComponent("real.json")
        let link = folder.appendingPathComponent("config.json")
        try entry.write(to: real)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        try body(real, link, folder)
    }

    @Test("a config file that is a symbolic link is edited where it really is")
    func linkResolvesToItsTarget() throws {
        // Input: config.json is a link to real.json. Expected: the edited file is real.json, the file the link points at.
        try withLinkedConfig { real, link, _ in
            let edited = ConfigLocation.editedFile(for: link)
            #expect(edited.path == real.resolvingSymlinksInPath().path)
        }
    }

    @Test("a plain config file is edited at its own path")
    func plainFileIsItself() throws {
        // Input: real.json, which is not a link. Expected: the same file.
        try withLinkedConfig { real, _, _ in
            #expect(ConfigLocation.editedFile(for: real).path == real.resolvingSymlinksInPath().path)
        }
    }

    @Test("a save through the resolved file keeps the link, and the target gets the draft")
    func saveKeepsTheLink() throws {
        // Input: a changed draft saved to the resolved file. Expected: the save writes, config.json is still a link,
        // and real.json holds the change.
        try withLinkedConfig { real, link, _ in
            let loaded = ConfigDocument(barHeight: 30, groups: PrebuiltGroups.all)
            let draft = ConfigDocument(barHeight: 31, groups: PrebuiltGroups.all)
            let outcome = EditSave.save(
                draft: draft, loaded: loaded, entryData: entry, fileURL: ConfigLocation.editedFile(for: link),
                access: DiskConfigFiles())
            #expect(outcome == .written)
            let destination = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(destination == real.path)
            let saved = try Data(contentsOf: real)
            #expect(saved != entry)
        }
    }
}
