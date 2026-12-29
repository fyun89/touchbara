import Foundation
import Testing

@testable import TouchbaraSystem

/// The reading of the Applications folders for the Hidden list. A scan says whether no folder could be read,
/// which is the one case the Apps heading reports, and the reader runs the scan off the main thread and hands
/// back its result. Every folder is a temporary one, so the real Applications folders are never read.
@Suite("Installed app reading")
struct InstalledAppReadingTests {
    /// Input: two folders that exist and cannot be listed. Expected: the scan reports that no folder can be read.
    /// Why: the Apps heading says the folders cannot be read only when none of them can be.
    @Test("a scan where every existing folder is unreadable reports that no folder can be read")
    func everyFolderUnreadableIsReported() throws {
        let folder = try makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let first = try makeFolder(named: "First", in: folder, mode: 0o000)
        let second = try makeFolder(named: "Second", in: folder, mode: 0o000)
        defer { restore(first, second) }
        let scan = InstalledAppScanner(roots: [first, second]).scan()
        #expect(scan.unreadableRoots.count == 2)
        #expect(scan.noFolderCanBeRead)
    }

    /// Input: one folder that cannot be listed beside one that can, and it is empty. Expected: no folder is reported
    /// as the failed read, and the unreadable one is still named. Why: one folder failing alone is skipped without a
    /// message, so the Apps heading shows nothing for it.
    @Test("one readable folder beside an unreadable one is not a failed read")
    func oneReadableFolderIsEnough() throws {
        let folder = try makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let locked = try makeFolder(named: "Locked", in: folder, mode: 0o000)
        defer { restore(locked) }
        let open = try makeFolder(named: "Open", in: folder, mode: 0o755)
        let scan = InstalledAppScanner(roots: [locked, open]).scan()
        #expect(scan.unreadableRoots == [locked.path])
        #expect(scan.noFolderCanBeRead == false)
    }

    /// Input: a folder that does not exist. Expected: it is skipped silently, so nothing is unreadable and no failed
    /// read is reported. Why: a missing folder is not a folder that cannot be read.
    @Test("a missing folder is skipped and is not reported as unreadable")
    func missingFolderIsSkipped() throws {
        let folder = try makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let missing = folder.appending(path: "Missing", directoryHint: .isDirectory)
        let scan = InstalledAppScanner(roots: [missing]).scan()
        #expect(scan.unreadableRoots.isEmpty)
        #expect(scan.noFolderCanBeRead == false)
    }

    /// Input: a folder holding one app bundle, read by the reader off the main thread. Expected: the reader hands back
    /// the same scan the scanner gives, with the app in it. Why: the Hidden list reads the folders in the background
    /// and takes the result back, so the reader must return what the scan finds.
    @Test("the reader returns the scan of its folders")
    func readerReturnsTheScan() async throws {
        let folder = try makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let root = folder.appending(path: "Applications", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: root.appending(path: "Notes.app", directoryHint: .isDirectory),
            withIntermediateDirectories: true)
        let scanner = InstalledAppScanner(roots: [root])
        let read = await InstalledAppReader(scanner: scanner).read()
        #expect(read == scanner.scan())
        #expect(read.apps.map(\.name) == ["Notes"])
    }

    /// Creates a folder named `name` in `parent` with the POSIX `mode`, so a test can make it unreadable.
    private func makeFolder(named name: String, in parent: URL, mode: Int) throws -> URL {
        let url = parent.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
        return url
    }

    /// Puts the folders back to a mode the test can remove them with.
    private func restore(_ folders: URL...) {
        for folder in folders {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        }
    }

    /// A fresh temporary folder for one test, with a unique name.
    private func makeTemporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "touchbara-reading-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
