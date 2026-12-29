import Foundation
import Testing
import TouchbaraCore
import TouchbaraSystem

/// The implicit update writes the file config.json really is when it writes, which is where Edit Bar edits it at
/// each start. A config.json that became a symbolic link, or was re-linked, after launch is followed, and the link
/// stays in place. A file another hand wrote behind a link is never written over. These tests use the real disk in
/// a temporary folder, since the symbolic link is a property of the disk.
@Suite("The config owner's implicit update follows the config.json link")
struct ConfigOwnerFollowsLinkTests {
    /// The start of a run whose file read as the defaults.
    private func launchStartup() -> ConfigStartup {
        ConfigStartup(config: .defaults, message: nil, note: nil, access: .open)
    }

    /// The owner of a run that started on the file at `configFile`, reading and writing the disk.
    private func launchedOwner(_ configFile: URL) -> ConfigOwner {
        ConfigOwner(
            startup: launchStartup(), configURL: configFile, locate: ConfigLocation.editedFile(for:),
            access: DiskConfigFiles())
    }

    /// The bytes of the defaults, which every file of these tests holds at the start.
    private func defaultBytes() throws -> Data {
        try ConfigDocument.defaults.encoded()
    }

    /// Where the symbolic link at `link` points, or nil when `link` is not a symbolic link.
    private func linkDestination(_ link: URL) -> String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)
    }

    /// Replaces whatever is at `link` with a symbolic link to `target`, as a user does when re-linking config.json.
    private func relink(_ link: URL, to target: URL) throws {
        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
    }

    /// The config the file at `file` reads as, or nil when the file does not read as a clean config.
    private func config(in file: URL) throws -> ConfigDocument? {
        guard case .document(let config) = ConfigParser.parse(try Data(contentsOf: file)) else { return nil }
        return config
    }

    /// Input: config.json is a regular file when the owner starts on it. After launch its bytes move to a file in
    /// another folder, config.json becomes a symbolic link to that file, and one implicit update changes the return
    /// clicks with no Edit Bar save in between. Expected: `.written`, config.json is still the link, and the file it
    /// points at holds the change. Why: the implicit update writes where config.json really is when it writes, as
    /// Edit Bar does, since a write to the link path would replace the link with a regular file and leave the
    /// target stale.
    @Test("an implicit update writes through a config.json that became a symbolic link after launch")
    func aLinkMadeAfterLaunchIsWrittenThrough() throws {
        try withTemporaryDirectory { folder in
            let configFile = folder.appending(path: "config.json")
            let target = folder.appending(path: "dotfiles/touchbara.json")
            let bytes = try defaultBytes()
            try DiskConfigFiles().write(bytes, to: configFile)
            let owner = launchedOwner(configFile)
            #expect(owner.hold == nil, "the file at launch is the one the owner reads")
            try DiskConfigFiles().write(bytes, to: target)
            try FileManager.default.removeItem(at: configFile)
            try FileManager.default.createSymbolicLink(at: configFile, withDestinationURL: target)
            let outcome = owner.update { $0.returnClicks = .two }
            #expect(outcome == .written, "the file config.json points at now is the one the owner read")
            #expect(linkDestination(configFile) == target.path, "config.json is still a link to the target")
            let written = try config(in: target)
            #expect(written?.returnClicks == .two, "the target holds the change")
        }
    }

    /// Input: config.json links to `first` when the owner starts. After launch it is re-linked to `second`, which
    /// holds the same bytes, and one implicit update changes the return clicks. Expected: `.written`, the link points
    /// at `second`, `second` holds the change, and `first` is left as it was. Why: an implicit update follows a link
    /// that was moved after launch, as Edit Bar does at its start, and the file the link left is never written.
    @Test("an implicit update follows a config.json that was re-linked after launch")
    func aRelinkAfterLaunchIsFollowed() throws {
        try withTemporaryDirectory { folder in
            let configFile = folder.appending(path: "config.json")
            let first = folder.appending(path: "first/touchbara.json")
            let second = folder.appending(path: "second/touchbara.json")
            let bytes = try defaultBytes()
            try DiskConfigFiles().write(bytes, to: first)
            try DiskConfigFiles().write(bytes, to: second)
            try FileManager.default.createSymbolicLink(at: configFile, withDestinationURL: first)
            let owner = launchedOwner(configFile)
            #expect(owner.hold == nil, "the link at launch is read through to its file")
            try relink(configFile, to: second)
            let outcome = owner.update { $0.returnClicks = .two }
            #expect(outcome == .written, "the file the link points at now is the one the owner read")
            #expect(
                linkDestination(configFile) == second.path,
                "config.json is still a link, now to the second file")
            let written = try config(in: second)
            #expect(written?.returnClicks == .two, "the second file holds the change")
            #expect(try Data(contentsOf: first) == bytes, "the file the link left is not written")
        }
    }

    /// Input: config.json links to `first` when the owner starts. It is then re-linked to `second`, which another
    /// hand wrote with other bytes, and one implicit update changes the return clicks. Expected: `.heldInMemory`
    /// with `.fileChanged`, nothing is written, and both files keep their bytes. Why: the file the link points at now
    /// is not the file the owner read, so it is never written over, and the change is held until Edit Bar saves.
    @Test("an implicit update holds when the file a link was moved to holds another hand's bytes")
    func aRelinkToAnotherHandsFileIsHeld() throws {
        try withTemporaryDirectory { folder in
            let configFile = folder.appending(path: "config.json")
            let first = folder.appending(path: "first/touchbara.json")
            let second = folder.appending(path: "second/touchbara.json")
            let bytes = try defaultBytes()
            let foreign = Data("changed by another hand".utf8)
            try DiskConfigFiles().write(bytes, to: first)
            try DiskConfigFiles().write(foreign, to: second)
            try FileManager.default.createSymbolicLink(at: configFile, withDestinationURL: first)
            let owner = launchedOwner(configFile)
            try relink(configFile, to: second)
            let outcome = owner.update { $0.returnClicks = .two }
            #expect(
                outcome == .heldInMemory(.fileChanged),
                "the file behind the link is not the one the owner read")
            #expect(try Data(contentsOf: second) == foreign, "the other hand's file is never written over")
            #expect(try Data(contentsOf: first) == bytes, "the file the link left is not written")
        }
    }

    /// Input: config.json links to `first` when the owner starts. An Edit Bar save writes `first`, the file the
    /// session read, with the return clicks changed. Then config.json is re-linked to `second`, which holds the bytes
    /// the save wrote, and one implicit update changes the app views switch. Expected: the save is `.written`, the
    /// update is `.written`, the link points at `second`, `second` holds both changes, and `first` keeps the bytes
    /// the save wrote. Why: after a save the owner keeps writing the saved file only while config.json still resolves
    /// to where the save found it, so a link moved since then is followed, as Edit Bar follows it at its next start.
    @Test("an implicit update after an edit save follows a config.json re-linked since the save")
    func aRelinkAfterAnEditSaveIsFollowed() throws {
        try withTemporaryDirectory { folder in
            let configFile = folder.appending(path: "config.json")
            let first = folder.appending(path: "first/touchbara.json")
            let second = folder.appending(path: "second/touchbara.json")
            let bytes = try defaultBytes()
            try DiskConfigFiles().write(bytes, to: first)
            try FileManager.default.createSymbolicLink(at: configFile, withDestinationURL: first)
            let owner = launchedOwner(configFile)
            var draft = ConfigDocument.defaults
            draft.returnClicks = .two
            let saved = owner.saveEdit(draft: draft, loaded: .defaults, entryData: bytes, fileURL: first)
            #expect(saved == .written, "the edit save writes the file the session read")
            let savedBytes = try Data(contentsOf: first)
            try DiskConfigFiles().write(savedBytes, to: second)
            try relink(configFile, to: second)
            let outcome = owner.update { $0.appViewsTakeOver = false }
            #expect(outcome == .written, "the file the link points at now is the one the owner read")
            #expect(
                linkDestination(configFile) == second.path,
                "config.json is still a link, now to the second file")
            let written = try config(in: second)
            #expect(written?.appViewsTakeOver == false, "the second file holds the update")
            #expect(written?.returnClicks == .two, "the second file keeps the change the save wrote")
            #expect(
                try Data(contentsOf: first) == savedBytes,
                "the file the save wrote is left as the save wrote it")
        }
    }
}
