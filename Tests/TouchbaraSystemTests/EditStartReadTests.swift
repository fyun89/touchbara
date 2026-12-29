import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A config file store with one file: its bytes, or a read that throws `error` when one is set. Writes are not kept.
private final class StartReadFiles: ConfigFileAccess, @unchecked Sendable {
    private let data: Data?
    private let error: Error?

    init(data: Data? = nil, error: Error? = nil) {
        self.data = data
        self.error = error
    }

    func read(_ url: URL) throws -> Data? {
        if let error {
            throw error
        }
        return data
    }

    func write(_ data: Data, to url: URL) throws {}
}

/// The error a read raises when a test makes the reads fail.
private struct ReadRefused: Error {}

/// Edit Bar and the Functions tab start from config.json by one rule: the config the file holds when it can
/// be used, the config in memory when there is no file, and no edit when the file cannot be used, with the
/// notice for a file found unusable while the app runs.
@Suite("The read an edit starts from")
struct EditStartReadTests {
    /// The config file of these tests, a path that no test creates on disk.
    private static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// Input: no file, and a config in memory of one group. Expected: the edit starts on the in-memory config, and no
    /// bytes are kept for a save to check. Why: a missing file starts from the config the app holds, as Edit Bar always
    /// has.
    @Test("with no file the edit starts on the config in memory and keeps no bytes")
    func missingFileStartsOnTheConfigInMemory() {
        let inMemory = ConfigDocument(groups: [PrebuiltGroups.functionKeys])
        let result = EditStartRead.read(fileURL: Self.file, access: StartReadFiles(), inMemory: inMemory)
        #expect(result == .started(config: inMemory, entryData: nil))
    }

    /// Input: a usable file holding the defaults, and a config in memory of one group. Expected: the edit starts on the
    /// file's config and keeps the bytes it read, so a save checks against them. Why: a usable file is what an edit
    /// starts from, so a hand edit made after launch is used and not the config in memory.
    @Test("a usable file starts the edit on its own config and keeps the bytes it read")
    func usableFileStartsOnItsOwnConfig() throws {
        let data = try ConfigDocument.defaults.encoded()
        let inMemory = ConfigDocument(groups: [PrebuiltGroups.functionKeys])
        let result = EditStartRead.read(
            fileURL: Self.file, access: StartReadFiles(data: data), inMemory: inMemory)
        #expect(result == .started(config: ConfigDocument.defaults, entryData: data))
    }

    /// Input: a file with a bad height, which the reader can still use. Expected: the edit starts on it, with the bad
    /// value at its default, and keeps the bytes it read. Why: a file with warnings stays usable, so Edit Bar starts on
    /// it with the warnings listed elsewhere.
    @Test("a file with warnings starts the edit, with each bad value at its default")
    func fileWithWarningsStillStarts() throws {
        let data = Data(#"{"version":2,"note":"hello","bar":{"height":"tall"}}"#.utf8)
        let result = EditStartRead.read(
            fileURL: Self.file, access: StartReadFiles(data: data), inMemory: .defaults)
        guard case .started(let config, let entryData) = result else {
            Issue.record("a file with warnings should start the edit, got \(result)")
            return
        }
        #expect(entryData == data)
        #expect(config.barHeight == ConfigDocument.defaults.barHeight, "the bad height takes its default")
    }

    /// Input: a file that is not JSON. Expected: no edit starts, the note names the file and says it could not be used,
    /// and the notice is the one for a file found unusable while the app runs, which says Edit Bar stays off.
    @Test("an unusable file refuses the edit and raises the notice for a file found while the app runs")
    func unusableFileRefusesWithTheWhileRunningNotice() throws {
        let access = StartReadFiles(data: Data("not json".utf8))
        let result = EditStartRead.read(fileURL: Self.file, access: access, inMemory: .defaults)
        guard case .refused(let note, let issue) = result else {
            Issue.record("an unusable file should refuse the edit, got \(result)")
            return
        }
        #expect(note.contains("could not be used"), "\(note)")
        guard case .unusableWhileRunning? = issue else {
            Issue.record("the notice should be the while-running kind, got \(String(describing: issue))")
            return
        }
    }

    /// Input: a file from a newer Touchbara. Expected: the edit is refused and the notice is the
    /// newer-version notice for a file found while the app runs. Why: the notice names the file and
    /// says Edit Bar stays off for it.
    @Test("a newer file refuses the edit with the newer-version notice")
    func newerFileRefusesWithTheNewerVersionNotice() {
        let result = EditStartRead.read(
            fileURL: Self.file, access: StartReadFiles(data: Data(#"{"version": 99}"#.utf8)),
            inMemory: .defaults)
        guard case .refused(let note, let issue) = result else {
            Issue.record("a newer file should refuse the edit, got \(result)")
            return
        }
        #expect(note.contains("newer"), "\(note)")
        #expect(issue == .newerVersionWhileRunning)
    }

    /// Input: a file in the old format. Expected: the edit is refused with a note that says so, and no notice, since
    /// the launch flow asks about the old file itself. Why: a second question at Edit Bar would repeat the launch flow.
    @Test("an old-format file refuses the edit without a notice, since the launch flow asks about it")
    func oldFormatRefusesWithoutANotice() throws {
        let data = Data(#"{"functionKeys": [], "controls": []}"#.utf8)
        let result = EditStartRead.read(
            fileURL: Self.file, access: StartReadFiles(data: data), inMemory: .defaults)
        guard case .refused(let note, let issue) = result else {
            Issue.record("an old-format file should refuse the edit, got \(result)")
            return
        }
        #expect(note.contains("old format"), "\(note)")
        #expect(issue == nil)
    }

    /// Input: the launch gate blocks the file and gives its own message. Expected: the edit is refused with that
    /// message and no notice, since the menu already says why. Why: the gate is the one reader of config.json after
    /// launch.
    @Test("a file the gate blocks refuses the edit with the gate's message and no notice")
    func blockedFileRefusesWithTheGatesMessage() {
        let blocked = ConfigFileAccessBlocked(message: "Config is blocked by the launch.")
        let result = EditStartRead.read(
            fileURL: Self.file, access: StartReadFiles(error: blocked), inMemory: .defaults)
        #expect(result == .refused(note: "Config is blocked by the launch.", issue: nil))
    }

    /// Input: the read fails for another reason. Expected: the edit is refused, the note says the file could not be
    /// read, and the notice is the while-running unusable kind. Why: a file that cannot be read is one Edit Bar cannot
    /// use.
    @Test("a file that cannot be read refuses the edit with a notice for a file found while the app runs")
    func unreadableFileRefusesWithANotice() throws {
        let result = EditStartRead.read(
            fileURL: Self.file, access: StartReadFiles(error: ReadRefused()), inMemory: .defaults)
        guard case .refused(let note, let issue) = result else {
            Issue.record("an unreadable file should refuse the edit, got \(result)")
            return
        }
        #expect(note.contains("could not be read"), "\(note)")
        guard case .unusableWhileRunning? = issue else {
            Issue.record("the notice should be the while-running kind, got \(String(describing: issue))")
            return
        }
    }
}
