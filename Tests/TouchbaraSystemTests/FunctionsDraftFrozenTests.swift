import CoreGraphics
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// An in-memory config file for these tests: the bytes of each path, and every write asked for, in order. The owner
/// of the draft writes through it, so a write made while the draft is frozen is seen here.
private final class FrozenFiles: ConfigFileAccess, @unchecked Sendable {
    /// The bytes of each path, as the test put them there or a write left them.
    private var files: [URL: Data]
    /// The paths the writes touched, in order.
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
}

/// The Functions tab draft while Edit Bar holds config.json. The draft the tab kept from before Edit Bar is shown
/// greyed, so it is frozen: it is never edited, saved, reverted or compared with the file, a write its owner makes
/// does not reach it, and a draft first loaded while frozen reads the file and writes nothing.
@Suite("Functions tab draft: frozen while Edit Bar holds the file")
struct FunctionsDraftFrozenTests {
    /// The config file of these tests, a path that no test creates on disk.
    private static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// The bar width of these tests, wide enough that no edit is refused for a full bar.
    private static let wideBar: CGFloat = 1200

    /// A narrower bar for the width test: at 1000 points the last two default rows are dropped.
    private static let narrowBar: CGFloat = 1000

    /// A draft over `files` with the owner the app builds, which holds the defaults while the file is missing. The
    /// owner is returned too, so a test can write config.json the way Edit Bar's Done writes it.
    private func makeDraft(_ files: FrozenFiles) -> (FunctionsDraft, ConfigOwner) {
        let owner = ConfigOwner(
            startup: ConfigStartup(config: .defaults, message: nil, note: nil, access: .open),
            configURL: Self.file, locate: { $0 }, access: files)
        let draft = FunctionsDraft(fileURL: Self.file, access: files, owner: owner)
        return (draft, owner)
    }

    /// A clean draft that read the default config, with one picture button waiting in Hidden, out of a fake file.
    /// That is the state the tab keeps when Edit Bar starts, before anything is frozen, and the button is what the
    /// button edits change. Each call makes a new file and draft, so tests never share state.
    private func loadedDraft() throws -> (draft: FunctionsDraft, files: FrozenFiles) {
        let document = PictureTabs.documentWithPictureButton(named: PictureTabs.savedName)
        let files = FrozenFiles(files: [Self.file: try document.encoded()])
        let (draft, _) = makeDraft(files)
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        return (draft, files)
    }

    /// Input: a draft that is not frozen, then frozen. Expected: `isFrozen` is false before and true after, and a
    /// draft that is unfrozen again reports false. Why: the tab must know whether the bar holds the file, and the
    /// freeze must end with the bar, so the draft can take edits again once the tab reads the file afresh.
    @Test("a draft is frozen and unfrozen by the lock, and reports which it is")
    func aDraftReportsWhetherItIsFrozen() throws {
        let (draft, _) = try loadedDraft()
        #expect(!draft.isFrozen)
        draft.setFrozen(true)
        #expect(draft.isFrozen)
        draft.setFrozen(false)
        #expect(!draft.isFrozen)
    }

    /// The edits the tab makes on the shown group and on the list of groups, each with the name a failure message
    /// uses. A closure makes its edit on the draft it is given and returns whether the edit applied. It is a function,
    /// not a stored value, so the closures hold no shared state.
    private static func frozenEdits() -> [(name: String, edit: (FunctionsDraft) -> Bool)] {
        [
            ("hide", { $0.hide("esc") }),
            ("move down", { $0.move("esc", by: 1) }),
            ("reset group", { $0.resetGroup() }),
            (
                "show the last group",
                { draft in
                    guard let last = draft.session?.resultingConfig.groups.last?.id else { return false }
                    return draft.showGroup(last)
                }
            ),
            ("add a group", { $0.addGroup() != nil }),
            (
                "rename the first group",
                { draft in
                    guard let id = draft.session?.resultingConfig.groups.first?.id else { return false }
                    return draft.renameGroup(id, to: "Renamed")
                }
            ),
            (
                "give the first group an icon",
                { draft in
                    guard let id = draft.session?.resultingConfig.groups.first?.id else { return false }
                    return draft.setSymbol("star", of: id)
                }
            ),
            (
                "move the first group down",
                { draft in
                    guard let id = draft.session?.resultingConfig.groups.first?.id else { return false }
                    return draft.moveGroup(id, to: 1)
                }
            ),
            (
                "remove the first group, which is not the last",
                { draft in
                    guard let id = draft.session?.resultingConfig.groups.first?.id else { return false }
                    return draft.removeGroup(id)
                }
            )
        ]
    }

    /// The edits the tab makes on the buttons: one adds a button, and one replaces the button the file holds. They
    /// sit in a list of their own, which the test runs after `frozenEdits()`, so that neither function is longer
    /// than the linter allows. A closure makes its edit on the draft it is given and returns whether it applied.
    private static func buttonEdits() -> [(name: String, edit: (FunctionsDraft) -> Bool)] {
        [
            (
                "add a button",
                { draft in
                    let button = PictureTabs.deployButton(picture: PictureTabs.savedName)
                    let outcome = draft.addButton(button, after: nil, width: PictureTabs.measure)
                    return PictureTabs.addedID(outcome) != nil
                }
            ),
            (
                "replace the button the file holds",
                { draft in
                    draft.replaceButton(
                        "button-deploy", with: PictureTabs.deployButton(picture: PictureTabs.savedName),
                        width: PictureTabs.measure)
                }
            )
        ]
    }

    /// Input: a clean draft that is frozen, then each of eleven edits the tab makes: Hide, Move down, Reset Group, the
    /// switch to the last group, the group edits (add a group, rename, give an icon, move, and remove a group that is
    /// not the last), and the button edits (add a button, replace the button the file holds). Expected: each edit
    /// applies on a draft that is not frozen (the control), and on the frozen draft each returns false, leaves the
    /// session as it was and leaves the draft clean. Why: the frozen draft is only shown greyed, so no edit may reach
    /// it, since an edit would be a second editor of config.json while Edit Bar holds the file: the tab is
    /// dimmed and read-only.
    @Test("every edit is refused on a frozen draft, and the same edit applies when the draft is not frozen")
    func everyEditIsRefusedWhileFrozen() throws {
        for (name, edit) in Self.frozenEdits() + Self.buttonEdits() {
            let (control, _) = try loadedDraft()
            #expect(edit(control), "control: \(name) applies to a draft that is not frozen")
            let (frozen, _) = try loadedDraft()
            frozen.setFrozen(true)
            let before = frozen.session
            #expect(!edit(frozen), "\(name) is refused while the draft is frozen")
            #expect(frozen.session == before, "\(name) leaves the frozen session as it was")
            #expect(!frozen.isDirty, "\(name) leaves the frozen draft clean")
        }
    }

    /// Input: a draft that Hide changed, then frozen, then saved. Expected: save returns nil, no path is written, and
    /// the session is the one Hide made. Why: a frozen draft is never saved, not even one that held a change when it
    /// froze, since config.json belongs to Edit Bar until Edit Bar ends.
    @Test("a frozen draft writes nothing when it is saved, even one that held a change when it froze")
    func aFrozenDraftIsNeverSaved() throws {
        let (draft, files) = try loadedDraft()
        #expect(draft.hide("esc"))
        draft.setFrozen(true)
        let frozenSession = draft.session
        #expect(draft.save() == nil, "a frozen draft has nothing to save")
        #expect(files.writes.isEmpty, "no path is written while the draft is frozen")
        #expect(draft.session == frozenSession, "the save leaves the session as it was")
    }

    /// Input: a draft that Hide changed, then frozen, then reverted. Expected: the session still has the hide, and no
    /// path is written. Why: Revert reads the file back into the draft, which a frozen draft must not do, since the
    /// draft keeps the view it was frozen with until Edit Bar ends and the tab reads the file afresh.
    @Test("revert leaves a frozen draft as it was")
    func revertLeavesAFrozenDraftAsItWas() throws {
        let (draft, files) = try loadedDraft()
        #expect(draft.hide("esc"))
        draft.setFrozen(true)
        let frozenSession = draft.session
        draft.revert()
        #expect(draft.session == frozenSession, "revert keeps the frozen session")
        #expect(files.writes.isEmpty, "revert writes nothing")
    }

    /// Input: a frozen draft, then config.json written by its owner with return clicks at two, as Edit Bar's Done
    /// writes it. Expected: the draft keeps the baseline and the groups it showed before the write, and it is not
    /// dirty. Why: the frozen draft is kept only to be shown, so a write it did not make is neither taken in nor
    /// compared while the bar holds the file. When Edit Bar ends the tab reads the file afresh.
    @Test("a write of the owner does not rebase a frozen draft")
    func anOwnerWriteDoesNotRebaseAFrozenDraft() throws {
        let files = FrozenFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let (draft, owner) = makeDraft(files)
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        draft.setFrozen(true)
        let before = try #require(draft.session)
        _ = owner.update { $0.returnClicks = .two }
        let after = try #require(draft.session)
        #expect(after.original == before.original, "the frozen draft keeps the baseline it had")
        #expect(
            after.resultingConfig == before.resultingConfig, "the frozen draft keeps the groups it showed")
        #expect(!draft.isDirty, "the frozen draft is not compared with the new file")
    }

    /// Input: a frozen draft, then the bar narrows to 1000 points. Expected: the frozen draft takes the new width, it
    /// is still not dirty, and no path is written. Why: the width only decides which rows the lists mark as not shown,
    /// so a frozen draft keeps its marks true to the bar while it writes nothing.
    @Test("a frozen draft still takes the width of the bar, and that writes nothing")
    func aFrozenDraftFollowsTheBarWidth() throws {
        let (draft, files) = try loadedDraft()
        draft.setFrozen(true)
        draft.setBarWidth(Self.narrowBar)
        #expect(draft.session?.barWidth == Self.narrowBar)
        #expect(!draft.isDirty)
        #expect(files.writes.isEmpty)
    }

    /// Input: a draft that is frozen before it is ever loaded, which is a tab first shown during Edit Bar, then loaded
    /// at the wide bar. Expected: the load answers true, the lists hold the file's function-key rows and the pinned
    /// switch row, the draft is not dirty, and no path is written. Why: the tab shows its lists greyed even when it
    /// first appears while Edit Bar holds the file, and reading the file changes nothing, so the read is allowed.
    @Test("a draft first loaded while frozen shows the file's lists and writes nothing")
    func aDraftLoadedWhileFrozenShowsTheFile() throws {
        let files = FrozenFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let (draft, _) = makeDraft(files)
        draft.setFrozen(true)
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        let model = try #require(draft.listModel)
        #expect(model.displayed.count == 14, "the 13 function-key rows and the pinned group switch row")
        #expect(!draft.isDirty)
        #expect(files.writes.isEmpty)
    }

    /// Input: a frozen draft that is unfrozen, then Hide. Expected: Hide applies and the draft is dirty again. Why:
    /// once Edit Bar ends and the tab reads the file afresh, the draft is live, so it must take the edits of the user.
    @Test("a draft that is unfrozen takes edits again")
    func anUnfrozenDraftTakesEditsAgain() throws {
        let (draft, _) = try loadedDraft()
        draft.setFrozen(true)
        draft.setFrozen(false)
        #expect(draft.hide("esc"))
        #expect(draft.isDirty)
    }

    /// Input: a 16 by 16 PNG picked for the Esc item on a draft that is not frozen, then the same picture picked on a
    /// frozen draft. Expected: the control returns a name, and the frozen draft returns nil with no note, keeps its
    /// session and is not dirty. Why: a picture held while frozen would be written by a later save, and config.json
    /// belongs to Edit Bar until Edit Bar ends, so a frozen draft refuses every picture with no note.
    @Test(
        "a picture is refused on a frozen draft with no note, and the same pick applies when it is not frozen"
    )
    func aPictureIsRefusedWhileFrozen() throws {
        try withTemporaryDirectory { folder in
            let picture = folder.appending(path: "picked.png")
            try PictureFixtures.writePicture(to: picture, type: "public.png", width: 16, height: 16)
            let (control, _) = try loadedDraft()
            #expect(control.importPicture(fileAt: picture, forItem: "esc") != nil, "the control")
            let (frozen, _) = try loadedDraft()
            frozen.setFrozen(true)
            let before = frozen.session
            #expect(
                frozen.importPicture(fileAt: picture, forItem: "esc") == nil,
                "a frozen draft refuses the picture")
            #expect(frozen.message == nil, "a frozen draft shows no note for the refused picture")
            #expect(frozen.session == before, "the refused picture leaves the frozen session as it was")
            #expect(!frozen.isDirty, "the frozen draft is not dirty")
        }
    }

    /// Input: a 24 by 24 picture picked for the Esc item on a draft that is not frozen, then the draft is frozen,
    /// then the saved picture button "button-deploy", which waits in Hidden, is replaced with a button that shows
    /// the picture picked. Expected: the replace returns false, and the frozen draft still holds one picture, the
    /// one it held before the freeze, so no copy is held under the button's name. Why: a refused edit must leave
    /// the frozen draft as it was. Without the guard, the replace would first rename the held picture under the
    /// button's name, adding a second held copy, and only then be refused by apply.
    @Test("a refused replace on a frozen draft holds no picture under the button's name")
    func aRefusedReplaceWhileFrozenHoldsNoPicture() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(
                in: folder, document: PictureTabs.documentWithPictureButton(named: PictureTabs.savedName))
            let picked = try PictureTabs.pickedPicture(in: folder)
            let name = try #require(tab.draft.importPicture(fileAt: picked, forItem: "esc"))
            tab.draft.setFrozen(true)
            let applied = tab.draft.replaceButton(
                "button-deploy", with: PictureTabs.deployButton(picture: name), width: PictureTabs.measure)
            #expect(!applied, "a frozen draft refuses the replace")
            #expect(tab.draft.pendingPictures.count == 1, "the frozen draft holds only the picture it held")
        }
    }
}
