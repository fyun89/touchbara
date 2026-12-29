import CoreGraphics
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The Settings > Functions tab draft (`FunctionsDraft`), the second part: the save, and the writes the
/// config owner makes while the tab is open. The save goes through `ConfigOwner.saveEdit`, the one save
/// rule Edit Bar's Done uses, so the tab writes the bytes Edit Bar would write for the same edit: the file
/// is replaced after a byte check with `config.json.bak` made first, a draft file goes beside it when the
/// file changed behind the tab, and nothing is written when the draft equals what was loaded. Every write
/// the owner makes while the tab is open tells the draft, which takes the new document as its baseline and
/// keeps the edits of the tab.
@Suite("Functions tab draft: save and the owner's writes")
struct FunctionsDraftSaveTests {
    /// The config file of these tests, a path that no test creates on disk. It holds no symbolic link, so
    /// `ConfigLocation.editedFile` leaves it as it is and the fake files answer at exactly this path.
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// Where the save rule puts a draft beside the config file: the first free draft name beside it, built
    /// from the name of the config file itself.
    static let draftFile = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")

    /// The backup the save rule makes before it replaces the file, which holds the bytes the file held
    /// then.
    static let backupFile = URL(fileURLWithPath: "/Support/Touchbara/config.json.bak")

    /// The bar width a loaded tab of these tests starts at: 1200 points. The default row of 13 buttons
    /// needs 780 points, 13 gaps of 6 points and the 148 point group switch, 1006 with the two 14 point
    /// insets, so at 1200 the bar drops nothing and an edit is never refused for a full bar.
    static let wideBar: CGFloat = 1200

    /// The text the save rule gives when the file could not be written and no draft name beside it was
    /// free.
    static let couldNotSave = "Could not save config.json, and the draft could not be written beside it."

    /// Another hand writes this into the config file while the tab is open: the defaults with the return
    /// clicks at two, so the file is still a usable config and a reload reads it back. A foreign file that
    /// is not JSON would take the draft away at a reload instead of keeping the change a change.
    static func foreignDocument() -> ConfigDocument {
        var document = ConfigDocument.defaults
        document.returnClicks = .two
        return document
    }

    /// The config owner of the tab: a run that starts on the defaults with no message and no note, reading
    /// and writing the same fake store the tab reads. `locate` is the identity here, as in the load tests,
    /// since the config path of these tests is a plain file and not a symbolic link.
    private func makeOwner(_ files: SaveFiles) -> ConfigOwner {
        ConfigOwner(
            startup: ConfigStartup(config: .defaults, message: nil, note: nil, access: .open),
            configURL: Self.file, locate: { $0 }, access: files)
    }

    /// The tab over `files`, with the owner that reads and writes the same store, as the app builds both.
    /// The owner goes back to the test as well, so a test can make the owner write while the tab is open.
    private func makeTab(_ files: SaveFiles) -> (owner: ConfigOwner, draft: FunctionsDraft) {
        let owner = makeOwner(files)
        return (owner: owner, draft: FunctionsDraft(fileURL: Self.file, access: files, owner: owner))
    }

    /// A tab that loaded the fake file at the wide bar, on the first group of the document, with no message
    /// and no problem. Every save test starts here, so a save is never read against a draft that was made
    /// by hand.
    private func openedTab(_ files: SaveFiles) throws -> (owner: ConfigOwner, draft: FunctionsDraft) {
        let tab = makeTab(files)
        #expect(tab.draft.load(layer: nil, barWidth: Self.wideBar), "the tab reads the file it was given")
        return tab
    }

    /// A tab that loaded the fake file. Only the draft is returned, for a test that never makes the owner
    /// write.
    private func openedDraft(_ files: SaveFiles) throws -> FunctionsDraft {
        try openedTab(files).draft
    }

    /// Input: config.json holds the default bytes, the tab read them, f1 was hidden, then `save()` runs.
    /// Expected: `.written`, config.json holds the encoding of the draft, config.json.bak holds the bytes
    /// the file held before, `isDirty` is false, no message stands and `onChange` ran once. Why: the save
    /// is the Edit Bar rule, which backs the file up before it replaces it, and a write that reached the
    /// file leaves the draft equal to what is on disk now, so the tab is clean and is redrawn once for the
    /// save.
    @Test("an edit and a save write the file, back the old bytes up and leave the draft clean")
    func anEditAndASaveWriteTheFile() throws {
        let before = try ConfigDocument.defaults.encoded()
        let files = SaveFiles(files: [Self.file: before])
        let draft = try openedDraft(files)
        #expect(draft.hide("f1"))
        let written = try #require(draft.session).resultingConfig.encoded()
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.save() == .written)
        #expect(files.bytes(at: Self.file) == written, "config.json holds the draft")
        #expect(files.bytes(at: Self.backupFile) == before, "the old bytes are backed up first")
        #expect(files.names() == ["config.json.bak", "config.json"], "the backup is the first write")
        #expect(draft.isDirty == false, "the draft is what the file holds now")
        #expect(draft.message == nil, "a written save has nothing to say")
        #expect(changes == 1, "a save tells the tab once")
    }

    /// Input: the tab loaded the file, made no edit, then `save()`. Expected: `.unchanged`, nothing was
    /// written at all, not the file, not a backup and not a draft beside it, and no message stands. Why:
    /// the save rule writes nothing when the draft equals what was loaded, so a clean tab never touches the
    /// file.
    @Test("a save with no edit writes nothing")
    func aSaveWithNoEditWritesNothing() throws {
        let files = SaveFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let draft = try openedDraft(files)
        #expect(draft.isDirty == false)
        #expect(draft.save() == .unchanged)
        #expect(files.writes.isEmpty, "a clean tab writes no file, no backup and no draft")
        #expect(draft.message == nil)
    }

    /// Input: one edit, f1 hidden, made twice through the two entry points of the app: the tab, through
    /// `FunctionsDraft.save()` over the first store, and Edit Bar's own way, an `EditSession` made by hand
    /// and `ConfigOwner.saveEdit`, over a second store that holds the same bytes. Expected: both write the
    /// same bytes to config.json and the same bytes to config.json.bak. Why: one save rule serves both
    /// entry points, so a file the tab writes is a file Edit Bar would have written for the same edit.
    @Test("the tab and Edit Bar write the same bytes for the same edit")
    func theTabAndEditBarWriteTheSameBytes() throws {
        let before = try ConfigDocument.defaults.encoded()
        let tabFiles = SaveFiles(files: [Self.file: before])
        let draft = try openedDraft(tabFiles)
        #expect(draft.hide("f1"))
        #expect(draft.save() == .written)

        let barFiles = SaveFiles(files: [Self.file: before])
        let owner = makeOwner(barFiles)
        let layer = PrebuiltGroups.functionKeys.id
        var session = try #require(EditSession(config: .defaults, layer: layer, barWidth: Self.wideBar))
        #expect(session.remove("f1") == .applied)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: before, fileURL: Self.file)
        #expect(outcome == .written)
        let tabBytes = try #require(tabFiles.bytes(at: Self.file))
        let barBytes = try #require(barFiles.bytes(at: Self.file))
        #expect(tabBytes == barBytes, "the same file bytes")
        let tabBackup = try #require(tabFiles.bytes(at: Self.backupFile))
        let barBackup = try #require(barFiles.bytes(at: Self.backupFile))
        #expect(tabBackup == barBackup, "the same backup bytes")
    }

    /// Input: the tab loaded the file, f1 was hidden, another hand then wrote other valid bytes into
    /// config.json, and `save()` runs. Expected: `.draftWritten(.fileChanged, draft:)` naming
    /// config.draft.json, config.json keeps the bytes of the other hand, no backup is written, the draft
    /// stays dirty and the message names the draft file and says config.json was not changed. Why: the byte
    /// check of the save rule finds a file that moved behind the tab, so the draft goes beside it and stays
    /// dirty, since the changes were not applied.
    @Test("a file another hand changed sends the draft beside it and keeps the draft dirty")
    func aFileAnotherHandChangedSendsTheDraftBesideIt() throws {
        let before = try ConfigDocument.defaults.encoded()
        let foreign = try Self.foreignDocument().encoded()
        let files = SaveFiles(files: [Self.file: before])
        let draft = try openedDraft(files)
        #expect(draft.hide("f1"))
        files.replace(foreign, at: Self.file)
        #expect(draft.save() == .draftWritten(.fileChanged, draft: Self.draftFile))
        #expect(files.bytes(at: Self.file) == foreign, "config.json is left as the other hand wrote it")
        #expect(files.names() == ["config.draft.json"], "only the draft file is written, no backup")
        #expect(draft.isDirty, "the draft stays dirty, since the changes were not applied")
        let message = try #require(draft.message)
        #expect(message.contains("config.draft.json"), "\(message)")
        #expect(message.contains("config.json was not changed"), "\(message)")
    }

    /// Input: the tab loaded the file, f1 was hidden, every write to config.json and to a config.draft file
    /// fails, and `save()` runs. Expected: `.failed` with the text the save rule gives, `isDirty` stays
    /// true and the message of the tab is that failure text. Why: a save that could not be written keeps
    /// the draft, since the changes are nowhere on disk, and says why, so the user can fix the problem and
    /// try again.
    @Test("a save that could not be written keeps the draft and shows why")
    func aSaveThatCouldNotBeWrittenKeepsTheDraft() throws {
        let files = SaveFiles(
            files: [Self.file: try ConfigDocument.defaults.encoded()],
            refusingWritesTo: ["config.json", "config.draft"])
        let draft = try openedDraft(files)
        #expect(draft.hide("f1"))
        let outcome = draft.save()
        guard case .some(.failed(let text)) = outcome else {
            Issue.record("expected a failed save, got \(String(describing: outcome))")
            return
        }
        #expect(text == Self.couldNotSave)
        #expect(draft.message == text, "the tab shows the reason of the failed save")
        #expect(draft.isDirty, "the draft is kept, since the changes reached no file")
    }

    /// Input: the tab loaded the file, f1 was hidden, another hand wrote another valid config into
    /// config.json and the save put the draft beside the file; then `revert()`. Expected: `revert()` reads
    /// config.json again, so the session is the document of the file and is clean, the message is gone, and
    /// both the file and the draft beside it are left exactly as they were. Why: Revert throws the draft
    /// away and reads the file again, and a draft that went beside the file stays on disk for the user to
    /// look at.
    @Test("revert after a draft went beside the file reads the file again and is clean")
    func revertAfterADraftBesideTheFileReadsTheFileAgain() throws {
        let before = try ConfigDocument.defaults.encoded()
        let foreign = try Self.foreignDocument().encoded()
        let files = SaveFiles(files: [Self.file: before])
        let draft = try openedDraft(files)
        #expect(draft.hide("f1"))
        files.replace(foreign, at: Self.file)
        #expect(draft.save() == .draftWritten(.fileChanged, draft: Self.draftFile))
        #expect(draft.isDirty, "the draft is kept after it went beside the file")
        draft.revert()
        #expect(draft.isDirty == false, "the file is read again, so nothing is a change")
        #expect(draft.session?.original == Self.foreignDocument(), "the draft is the document of the file")
        #expect(draft.message == nil, "Revert clears the note of the draft file")
        #expect(files.bytes(at: Self.file) == foreign, "Revert only reads the file")
    }

    /// Input: the tab loaded the file and hid f1, then the app made an implicit change with `owner.update {
    /// $0.appViewsTakeOver = false }`, which wrote the file, and then `save()` ran. Expected: the update is
    /// `.written`, the draft keeps f1 hidden and stays dirty, and the file the save writes holds both f1
    /// gone and `appViewsTakeOver` false. Why: a write the owner makes while the tab is open becomes the
    /// baseline of the open draft, which keeps its edits, so the save goes over the new file instead of
    /// landing beside it and instead of putting the owner's value back.
    @Test("an owner write while the tab is open rebases the draft and the save keeps both changes")
    func anOwnerWriteWhileTheTabIsOpenRebasesTheDraft() throws {
        let files = SaveFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let (owner, draft) = try openedTab(files)
        #expect(draft.hide("f1"))
        #expect(owner.update { $0.appViewsTakeOver = false } == .written)
        #expect(draft.isDirty, "a write of the owner does not take the edit of the tab away")
        #expect(draft.session?.items.contains(where: { $0.id == "f1" }) == false, "f1 is still hidden")
        #expect(draft.save() == .written)
        let bytes = try #require(files.bytes(at: Self.file))
        guard case .document(let config) = ConfigParser.parse(bytes) else {
            Issue.record("the file the save wrote does not read as a config")
            return
        }
        let shown = config.items(for: PrebuiltGroups.functionKeys.id)?.map(\.id)
        #expect(config.appViewsTakeOver == false, "the change of the owner is in the file")
        #expect(shown?.contains("f1") == false, "the edit of the tab is in the file")
    }

    /// Input: the tab loaded the file, made no edit, then `owner.update { $0.appViewsTakeOver = false }`
    /// wrote the file. Expected: `.written`, `isDirty` is false and `onChange` ran once. Why: the write is
    /// the document the clean draft now holds, so the draft is still no change, and the tab is redrawn once
    /// for the write.
    @Test("an owner write with a clean draft keeps it clean and redraws the tab once")
    func anOwnerWriteWithACleanDraftKeepsItClean() throws {
        let files = SaveFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let (owner, draft) = try openedTab(files)
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(owner.update { $0.appViewsTakeOver = false } == .written)
        #expect(draft.isDirty == false, "the draft is the document the file holds now")
        #expect(changes == 1, "a write the owner made tells the open tab once")
    }

    /// Input: the tab loaded the file and hid f1, then the Appearance tab applied a new look through the owner,
    /// `owner.update { $0.appearance = look }`, which wrote the file, and then `save()` ran. Expected: the apply is
    /// `.written`, the draft keeps f1 hidden and stays dirty, the save is `.written` with no message and no draft
    /// file beside the config, and the file the save writes holds both the look the apply wrote and f1 gone. Why: the
    /// apply is a write the owner makes while the tab is open, so it becomes the baseline of the open draft. It is
    /// not taken for a foreign change, which would send the save beside the file, and the save does not put back the
    /// look the tab loaded.
    @Test("an appearance apply keeps the tab's edit, and the save writes both")
    func anAppearanceApplyWhileTheTabHoldsAnEditKeepsBoth() throws {
        let files = SaveFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let (owner, draft) = try openedTab(files)
        #expect(draft.hide("f1"))
        let look = Appearance(
            style: .glass, classicColor: HexColor(red: 0, green: 0, blue: 0), classicOpacity: 1,
            glassTint: HexColor(red: 1, green: 0, blue: 0), labels: false)
        #expect(owner.update { $0.appearance = look } == .written)
        #expect(draft.isDirty, "the apply does not take the edit of the tab away")
        #expect(draft.session?.items.contains(where: { $0.id == "f1" }) == false, "f1 is still hidden")
        #expect(
            draft.save() == .written, "the apply is the file the save checks against, not a foreign change")
        #expect(draft.message == nil, "a save that reached the file says nothing")
        #expect(files.bytes(at: Self.draftFile) == nil, "no draft file is written beside the config")
        let bytes = try #require(files.bytes(at: Self.file))
        guard case .document(let config) = ConfigParser.parse(bytes) else {
            Issue.record("the file the save wrote does not read as a config")
            return
        }
        let shown = config.items(for: PrebuiltGroups.functionKeys.id)?.map(\.id)
        #expect(
            config.appearance == look, "the look the apply wrote is in the file, not the one the tab loaded")
        #expect(shown?.contains("f1") == false, "the edit of the tab is in the file")
    }

    /// Input: a tab that never loaded, and a tab whose load failed on a file that is not JSON; each is
    /// asked to save. Expected: nil from both and nothing written to either store. Why: with no session
    /// there is no draft to write, so a save says nothing happened and leaves every file alone.
    @Test("a save with nothing loaded writes nothing")
    func aSaveWithNothingLoadedWritesNothing() throws {
        let untouched = SaveFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        #expect(makeTab(untouched).draft.save() == nil, "a tab that never loaded has nothing to save")
        #expect(untouched.writes.isEmpty)

        let broken = SaveFiles(files: [Self.file: Data("not json".utf8)])
        let failed = makeTab(broken).draft
        #expect(failed.load(layer: nil, barWidth: Self.wideBar) == false)
        #expect(failed.save() == nil, "a file that could not be used leaves nothing to save")
        #expect(broken.writes.isEmpty)
    }

    /// Input: the tab loaded the file, hid f1 and saved, then hid f2 and saved again. Expected: both saves
    /// are `.written`, the file holds both removals, and config.json.bak holds the bytes of the first save,
    /// since the second save backs up what was there when it ran. Why: a written save moves the bytes the
    /// next save checks against on, so a second edit saves over the file the first save wrote instead of
    /// landing beside it.
    @Test("a second edit and save after a written save move on")
    func aSecondEditAndSaveAfterAWrittenSaveMoveOn() throws {
        let before = try ConfigDocument.defaults.encoded()
        let files = SaveFiles(files: [Self.file: before])
        let draft = try openedDraft(files)
        #expect(draft.hide("f1"))
        #expect(draft.save() == .written)
        let firstSave = try #require(files.bytes(at: Self.file))
        #expect(draft.hide("f2"))
        #expect(draft.save() == .written)
        let bytes = try #require(files.bytes(at: Self.file))
        guard case .document(let config) = ConfigParser.parse(bytes) else {
            Issue.record("the file does not read as a config")
            return
        }
        let shown = config.items(for: PrebuiltGroups.functionKeys.id)?.map(\.id)
        #expect(shown == (["esc"] + (3...12).map { "f\($0)" }), "\(String(describing: shown))")
        #expect(files.bytes(at: Self.backupFile) == firstSave, "the backup holds the bytes of the first save")
        #expect(
            files.names() == ["config.json.bak", "config.json", "config.json.bak", "config.json"],
            "each save backs up and then replaces the file")
    }

    /// Input: the tab loaded the file of the defaults, then an owner write set the Secondary Group to media keys while
    /// the tab was open, and the tab removes the media keys group and saves. Expected: the removal applies, `save()` is
    /// `.written`, and the file holds no Secondary Group and no main view that names media keys. Why: a Secondary Group
    /// that names a group the tab took away is dropped by the save as a main view is, so the file never holds a view to a
    /// group it does not have.
    @Test("a Secondary Group the owner wrote to a group the tab removes is not written by the save")
    func aSecondaryGroupToARemovedGroupIsNotWrittenBySave() throws {
        let files = SaveFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let (owner, draft) = try openedTab(files)
        #expect(owner.update { $0.secondaryGroup = PrebuiltGroups.mediaKeys.id } == .written)
        #expect(draft.removeGroup(PrebuiltGroups.mediaKeys.id), "the tab removes the media keys group")
        #expect(draft.save() == .written)
        let bytes = try #require(files.bytes(at: Self.file))
        guard case .document(let config) = ConfigParser.parse(bytes) else {
            Issue.record("the file the save wrote does not read as a config")
            return
        }
        #expect(config.secondaryGroup == nil, "the file holds no Secondary Group to the removed group")
        #expect(config.mainView != PrebuiltGroups.mediaKeys.id, "no main view names the removed group")
        #expect(
            config.groups.map(\.id) == [PrebuiltGroups.functionKeys.id], "the group is gone from the file")
    }
}

/// The error a write raises when a test told `SaveFiles` to refuse the writes to some files, as a full disk
/// or a folder the app may not write does.
private struct SaveRefused: Error {}

/// An in-memory config file for the save tests: the bytes of each path, the order of every write asked for,
/// and the name prefixes whose writes are refused, so a test can make a write fail. Reads answer from the
/// bytes, and a test may replace them by hand while the tab is open, as another program editing config.json
/// does.
private final class SaveFiles: ConfigFileAccess, @unchecked Sendable {
    /// The bytes of each file the test put here, by path.
    private var files: [URL: Data]
    /// The file names whose writes throw `SaveRefused`, by prefix. An empty list refuses no write.
    private let refusedPrefixes: [String]
    /// Every file a write was asked for, in the order the writes were asked for, one that failed included.
    private(set) var writes: [URL] = []

    init(files: [URL: Data] = [:], refusingWritesTo prefixes: [String] = []) {
        self.files = files
        self.refusedPrefixes = prefixes
    }

    func read(_ url: URL) throws -> Data? {
        files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        writes.append(url)
        if refusedPrefixes.contains(where: { url.lastPathComponent.hasPrefix($0) }) {
            throw SaveRefused()
        }
        files[url] = data
    }

    /// The bytes this store holds at `url`, or nil when there is no file there.
    func bytes(at url: URL) -> Data? {
        files[url]
    }

    /// The names of the files `writes` wrote, in order, so a test can name what a save touched.
    func names() -> [String] {
        writes.map { $0.lastPathComponent }
    }

    /// Puts the bytes another hand wrote at `url` in the store, without counting it as a write of the tab
    /// or of the owner, so a test can change the file behind the tab.
    func replace(_ data: Data, at url: URL) {
        files[url] = data
    }
}
