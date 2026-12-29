import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// An in-memory config file for these tests: the bytes of each path, and every write asked for, in order. A test may
/// replace the bytes by hand while the tab is open, as another program editing config.json does.
private final class ReloadFiles: ConfigFileAccess, @unchecked Sendable {
    private var files: [URL: Data]
    private(set) var writes: [URL] = []

    init(files: [URL: Data] = [:]) {
        self.files = files
    }

    func read(_ url: URL) throws -> Data? {
        files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        writes.append(url)
        files[url] = data
    }

    /// Replaces the bytes at `url`, as another hand does while the tab is open.
    func set(_ data: Data, at url: URL) {
        files[url] = data
    }

    /// The bytes this store holds at `url`, or nil when there is no file there.
    func bytes(at url: URL) -> Data? {
        files[url]
    }

    /// The names of the files the writes touched, in order.
    func names() -> [String] {
        writes.map { $0.lastPathComponent }
    }
}

/// The Functions tab draft after a save that went beside config.json, the config an edit starts from with no
/// file, and the notice for a file the draft cannot use. Edit Bar does each of these, and the tab does them
/// the same way.
@Suite("Functions tab draft: the reload after a draft save, the start config and the notice")
struct FunctionsDraftReloadTests {
    /// The config file of these tests, a path that no test creates on disk.
    private static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// Where a save goes beside config.json when the file changed behind the tab.
    private static let draftFile = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")

    /// The bar width of these tests, wide enough that no edit is refused for a full bar.
    private static let wideBar: CGFloat = 1200

    /// The bytes another hand writes into config.json while the tab is open: the defaults with the return clicks
    /// at two.
    private static func foreignBytes() throws -> Data {
        var document = ConfigDocument.defaults
        document.returnClicks = .two
        return try document.encoded()
    }

    /// A draft over `files`, whose owner holds the defaults, as the app builds both. `inMemory` is the config the draft
    /// starts on while there is no file, or nil to leave the draft to the owner's document.
    private func makeDraft(_ files: ReloadFiles, inMemory: (() -> ConfigDocument)? = nil) -> FunctionsDraft {
        let owner = ConfigOwner(
            startup: ConfigStartup(config: .defaults, message: nil, note: nil, access: .open),
            configURL: Self.file, locate: { $0 }, access: files)
        return FunctionsDraft(fileURL: Self.file, access: files, owner: owner, inMemory: inMemory)
    }

    /// Input: the tab loaded config.json, "f1" was hidden, another hand then wrote config.json, and the save went
    /// beside it as config.draft.json. Expected: the save keeps the draft dirty, and after `reloadAfterDraftSave` the
    /// draft is clean, its baseline is what the other hand wrote, the message still names the draft file, config.json
    /// is not changed, and a later save writes nothing. Why: after a draft save the tab ends the edit and reads the
    /// file again, as Edit Bar does, so the changes are not written again on every Save, full screen or quit.
    @Test(
        "after a save that went beside the file the draft reads the file again, clean, and keeps the message")
    func reloadAfterADraftSaveIsCleanAndKeepsTheMessage() throws {
        let files = ReloadFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let draft = makeDraft(files)
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        #expect(draft.hide("f1"))
        let other = try Self.foreignBytes()
        files.set(other, at: Self.file)
        #expect(draft.save() == .draftWritten(.fileChanged, draft: Self.draftFile))
        #expect(draft.isDirty, "the save alone keeps the draft dirty, and the reload is the tab's next step")
        let message = try #require(draft.message)
        draft.reloadAfterDraftSave()
        #expect(draft.isDirty == false)
        #expect(
            draft.session?.original.returnClicks == .two, "the reload reads the file the other hand wrote")
        #expect(draft.message == message, "the message still says where the changes went")
        #expect(files.bytes(at: Self.file) == other, "the reload changes nothing on disk")
        #expect(draft.save() == .unchanged)
        #expect(files.names() == ["config.draft.json"], "a later save writes nothing")
    }

    /// Input: a draft that was never loaded, and an observer of its changes. Expected: `reloadAfterDraftSave` reads
    /// nothing, changes nothing and tells nobody. Why: the tab asks for the reload after every draft save, and a save
    /// with no draft has no reload to make.
    @Test("a reload with no draft loaded changes nothing and tells nobody")
    func reloadWithNoDraftDoesNothing() {
        let draft = makeDraft(ReloadFiles())
        var changes = 0
        draft.onChange = { changes += 1 }
        draft.reloadAfterDraftSave()
        #expect(draft.session == nil)
        #expect(changes == 0)
    }

    /// Input: no file, and a draft whose app hands it a config in memory of one group, while the owner holds the
    /// defaults. Expected: the draft starts on the config in memory, as Edit Bar starts from the config the bar uses,
    /// and not on the owner's document. Why: the two differ after an Edit Bar save that went to a draft file, and the
    /// tab must start from what the bar shows.
    @Test("with no file the draft starts on the config the app hands it, not on the owner's document")
    func noFileStartsOnTheConfigInMemory() {
        let inMemory = ConfigDocument(groups: [PrebuiltGroups.functionKeys])
        let draft = makeDraft(ReloadFiles(), inMemory: { inMemory })
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        #expect(draft.session?.original == inMemory)
    }

    /// Input: a file that is not JSON when the draft loads. Expected: the load fails with a problem that
    /// names the file, and the app is told once of the notice for a file found unusable while the app runs.
    /// Why: Edit Bar raises that notice when it finds the file unusable, so the tab raises the same one.
    @Test(
        "a file the draft cannot use fails the load and reports the notice for a file found while the app runs"
    )
    func unusableFileReportsTheWhileRunningNotice() throws {
        let files = ReloadFiles(files: [Self.file: Data("not json".utf8)])
        let draft = makeDraft(files)
        var issues: [ConfigIssue] = []
        draft.onIssue = { issues.append($0) }
        #expect(draft.load(layer: nil, barWidth: Self.wideBar) == false)
        #expect(draft.problem?.contains("could not be used") == true, "\(String(describing: draft.problem))")
        #expect(issues.count == 1)
        guard case .unusableWhileRunning? = issues.first else {
            Issue.record("the notice should be the while-running kind, got \(issues)")
            return
        }
    }

    /// Input: a usable config file, loaded by the draft. Expected: the load succeeds and reports no notice. Why: a file
    /// the draft can use is not a problem, so the app is not told of one.
    @Test("a usable file loads without a notice")
    func usableFileReportsNoNotice() throws {
        let files = ReloadFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let draft = makeDraft(files)
        var issues: [ConfigIssue] = []
        draft.onIssue = { issues.append($0) }
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        #expect(issues.isEmpty)
    }
}
