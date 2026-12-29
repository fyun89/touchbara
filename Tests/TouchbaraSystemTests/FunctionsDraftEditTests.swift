import CoreGraphics
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The Settings > Functions tab draft (`FunctionsDraft`): the part of the tab that reads the config file the way
/// Edit Bar starts and applies the tab's edits to one `EditSession`. The tests below cover the first part only:
/// loading, hide, show, move, reset, group switch, revert, unload, the message of a refused edit, the problem of
/// a file that cannot be used, and the change notice the tab redraws on. Saving is a later part and goes through
/// the config owner, so nothing here writes a file.
@Suite("Functions tab draft: load and edits")
struct FunctionsDraftEditTests {
    /// The config file of these tests, a path that no test creates on disk. It holds no symbolic link, so
    /// `ConfigLocation.editedFile` leaves it as it is and the fake files answer at exactly this path.
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// The bar width the load tests use: 1200 points. The default row of 13 buttons of 60 points, 14 gaps of 6
    /// points, the 148 point group switch and the 38 point pin takes 1050 points, which with the two 14 point insets
    /// is 1078, so at 1200 the bar drops nothing and no row of a clean draft is marked.
    static let wideBar: CGFloat = 1200

    /// The wide bar with the room the pin takes: 1200 plus the pin's 38 points and its 6 point gap, 1244 points. At
    /// this width the default row has the room it had at 1200 before the pin counted, so a test that places items at
    /// the start of the row sees the layout it was written for.
    static let wideBarWithPin: CGFloat = wideBar + ItemDefaults.pinWidth + BarMargins.gap

    /// A narrower bar: at 1000 points the room is 1000 less two 14 point insets, 972 points. With the pin, the 13
    /// default buttons need 1050 points and the 12 need 984, both past the room, while the 11 need 918, which fits,
    /// so the layout drops the last two and exactly two rows are marked.
    static let narrowBar: CGFloat = 1000

    /// The ids of the default function-key items in bar order: esc, then f1 to f12.
    static let functionKeyIDs = ["esc"] + (1...12).map { "f\($0)" }

    /// The ids of the media-keys items in bar order, which is also the order the Hidden list offers them in
    /// while the function-key group is shown.
    static let mediaKeyIDs = [
        "previous", "play", "next", "volume", "mute", "keep-awake", "safari", "calculator"
    ]

    /// The draft of the tab over the fake files `files`, with a config owner that reads and writes the same
    /// fake file and holds `ownerDocument` while nothing has written the file. The owner is built the way the app
    /// builds it, so a load with no file falls back to the owner's document, as Edit Bar does.
    private func makeDraft(_ files: DraftFiles, ownerDocument: ConfigDocument = .defaults) -> FunctionsDraft {
        let owner = ConfigOwner(
            startup: ConfigStartup(config: ownerDocument, message: nil, note: nil, access: .open),
            configURL: Self.file, locate: { $0 }, access: files
        )
        return FunctionsDraft(fileURL: Self.file, access: files, owner: owner)
    }

    /// A draft that read the default config out of the fake file and started on the first group of the document
    /// at `width`, which is `wideBar` unless a test asks for another, with no message and no problem. Every edit test
    /// starts from here, so an edit is never read against a draft that was made by hand.
    private func loadedDraft(at width: CGFloat = Self.wideBar) throws -> FunctionsDraft {
        let files = DraftFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let draft = makeDraft(files)
        #expect(draft.load(layer: nil, barWidth: width))
        return draft
    }

    /// Input: the fake file holds the bytes of the default config, and the load is asked for no group. Expected:
    /// true, the session is the config of the file, it starts on function-keys, `isDirty` is false, Displayed
    /// holds the 13 function-key rows and the pinned group switch row, and there is no problem. A second load asks
    /// for a group the document does not have and still starts on the first group. Why: the tab starts as Edit Bar
    /// starts, on the config the file holds, and a group the file does not have would leave both lists empty, so
    /// the load falls back to the first group of the document.
    @Test("load reads the groups of the file and starts on the first group of the document")
    func loadStartsOnTheFirstGroup() throws {
        let files = DraftFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let draft = makeDraft(files)
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        let session = try #require(draft.session)
        #expect(session.original == ConfigDocument.defaults, "the session reads the config of the file")
        #expect(session.layer == PrebuiltGroups.functionKeys.id)
        #expect(draft.isDirty == false)
        #expect(draft.shownGroup == PrebuiltGroups.functionKeys.id)
        let model = try #require(draft.listModel)
        #expect(model.displayed.map(\.id) == Self.functionKeyIDs + [FunctionsRow.pinnedID])
        #expect(model.displayed.count == 14, "the 13 function-key rows and the pinned group switch row")
        #expect(model.displayed.allSatisfy { $0.isDimmed } == false)
        #expect(draft.problem == nil)
        #expect(draft.message == nil)
        #expect(draft.load(layer: GroupID("nowhere"), barWidth: Self.wideBar))
        #expect(draft.shownGroup == PrebuiltGroups.functionKeys.id, "an unknown group falls back")
    }

    /// Input: no file in the fake files, and an owner whose document holds one extra custom button on the
    /// function-key group. Expected: true, the session's config is that document, the custom button is shown,
    /// `isDirty` is false and there is no problem. Why: with no file the tab starts on the config in memory, as
    /// Edit Bar does, and the owner is the one place that holds it.
    @Test("load with no file starts on the config the owner holds")
    func loadWithoutAFileUsesTheOwnersDocument() throws {
        let extra = BarItem(id: "mine", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Mine")
        let group = PrebuiltGroups.functionKeys
        let own = BarGroup(id: group.id, name: group.name, symbol: group.symbol, items: group.items + [extra])
        let document = ConfigDocument(barHeight: 40, groups: [own, PrebuiltGroups.mediaKeys], unused: [])
        let draft = makeDraft(DraftFiles(), ownerDocument: document)
        #expect(draft.load(layer: nil, barWidth: Self.wideBar))
        let session = try #require(draft.session)
        #expect(session.original == document, "with no file the owner's document is the config")
        let shown = try #require(draft.listModel).displayed.map(\.id)
        #expect(shown == Self.functionKeyIDs + ["mine", FunctionsRow.pinnedID])
        #expect(draft.isDirty == false)
        #expect(draft.problem == nil)
    }

    /// Input: the fake file holds bytes that are not JSON. Expected: false, a problem that names the file and says
    /// it could not be used, no session, no list model and no shown group. Why: a file the one reader cannot use
    /// disables the tab, which then draws no row, and the reason names the file so the user can find it.
    @Test("a file that is not JSON gives a problem and no draft")
    func unusableFileGivesAProblem() throws {
        let draft = makeDraft(DraftFiles(files: [Self.file: Data("not json".utf8)]))
        #expect(draft.load(layer: nil, barWidth: Self.wideBar) == false)
        let problem = try #require(draft.problem)
        #expect(problem.contains(Self.file.path))
        #expect(problem.contains("could not be used"))
        #expect(draft.session == nil)
        #expect(draft.listModel == nil)
        #expect(draft.shownGroup == nil)
        #expect(draft.isDirty == false)
    }

    /// Input: the fake file throws on every read, as a file the folder will not open does. Expected: false, and a
    /// problem that says the file could not be read, with no draft. Why: an unreadable file is not used at all, so
    /// the tab must say why instead of drawing empty lists.
    @Test("a file that cannot be read gives a problem that says it could not be read")
    func unreadableFileGivesAProblem() throws {
        let draft = makeDraft(DraftFiles(readError: DraftReadRefused()))
        #expect(draft.load(layer: nil, barWidth: Self.wideBar) == false)
        let problem = try #require(draft.problem)
        #expect(problem.contains("could not be read"))
        #expect(draft.session == nil)
        #expect(draft.listModel == nil)
    }

    /// Input: the default config loaded, and `hide("f1")`. Expected: true, f1 leaves Displayed, Hidden offers the
    /// built-in f1 again after the three spacer rows and once only, `isDirty` is true, and no message stands. Why:
    /// Hide takes the row out of the bar, and a removed built-in is never kept in `unused`, so the inventory offers
    /// its definition back as an entry the tab can place again.
    @Test("hide takes a row out of the bar, and the inventory offers it back")
    func hideRemovesARow() throws {
        let draft = try loadedDraft()
        #expect(draft.hide("f1"))
        let model = try #require(draft.listModel)
        let shown = (["esc"] + (2...12).map { "f\($0)" }) + [FunctionsRow.pinnedID]
        #expect(model.displayed.map(\.id) == shown)
        #expect(model.hidden.prefix(3).map(\.id) == ["spacer", "spacer-wide", "spacer-extra-wide"])
        let offered = try #require(model.hidden.firstIndex { $0.id == "f1" })
        #expect(offered > 2, "f1 comes back after the three spacer rows")
        #expect(model.hidden.filter { $0.id == "f1" }.count == 1)
        #expect(draft.isDirty)
        #expect(draft.message == nil)
    }

    /// Input: the default config loaded at `wideBarWithPin`, 1244 points, the width at which the pin leaves the row the
    /// room 1200 left before the pin counted, and inventory entry 2 asked for at place 0, entry 0 asked for after "f2",
    /// entry 1 asked for after nothing, and
    /// entry 99 asked for, which the inventory does not have. Expected: the extra wide spacer stands first, the plain
    /// spacer stands between f2 and f3, the wide spacer is the last item before the pinned row, and entry 99 is refused
    /// with the unknown item note while the draft stays as it was. Why: Hidden lists the inventory, so a place, an item
    /// or the end of the list decides where the entry lands, and an entry the inventory does not offer cannot land
    /// anywhere.
    @Test("show places an inventory entry at a place, after an item, or at the end")
    func showPlacesAnInventoryEntry() throws {
        let byPlace = try loadedDraft(at: Self.wideBarWithPin)
        #expect(byPlace.show(inventoryIndex: 2, at: 0))
        let placed = try #require(byPlace.listModel).displayed.map(\.id)
        #expect(Array(placed.prefix(2)) == ["spacer-extra-wide", "esc"])
        #expect(byPlace.isDirty)

        let afterItem = try loadedDraft(at: Self.wideBarWithPin)
        #expect(afterItem.show(inventoryIndex: 0, after: "f2"))
        let between = try #require(afterItem.listModel).displayed.map(\.id)
        #expect(Array(between[2...4]) == ["f2", "spacer", "f3"])

        let atEnd = try loadedDraft(at: Self.wideBarWithPin)
        #expect(atEnd.show(inventoryIndex: 1, after: nil))
        let last = try #require(atEnd.listModel).displayed.suffix(2).map(\.id)
        #expect(Array(last) == ["spacer-wide", FunctionsRow.pinnedID])

        let unknown = try loadedDraft(at: Self.wideBarWithPin)
        #expect(unknown.show(inventoryIndex: 99, at: 0) == false)
        #expect(unknown.message == EditRefusalNote.text(for: .unknownItem))
        #expect(unknown.isDirty == false, "a refused show leaves the draft as it was")
    }

    /// Input: a config whose first group holds four fixed 100 point buttons "a" to "d" and whose second group is
    /// the media keys, read from the fake file and loaded at 644 points, then a spacer asked for at place 0 and a
    /// hide of "d". Expected: all four buttons are drawn and no row is marked at 644; the spacer is refused, since
    /// the row is exactly full, with `isDirty` still false and the message "The bar is full. Remove an item to make
    /// room."; the following hide is applied and clears the message. Why: the arithmetic is the layout's own, with the
    /// pin counted. The room is 644 less two 14 point insets, 616 points. Four buttons are 4 x 100 = 400, the gaps are
    /// 5 x 6 = 30 (three between the buttons, one before the group switch and one between the switch and the pin), the
    /// switch is 148 and the pin is 38: 400 + 30 + 148 + 38 = 616 exactly, so every button is drawn. A fifth item needs
    /// at least 622 points, so the layout drops the last button, which the bar drew before, and the insert is refused.
    @Test("a bar that is exactly full refuses one more item and an applied edit clears the message")
    func aFullBarRefusesOneMoreItem() throws {
        let buttons = ["a", "b", "c", "d"].map {
            BarItem(id: $0, kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(100))
        }
        let first = PrebuiltGroups.functionKeys
        let group = BarGroup(id: first.id, name: first.name, symbol: first.symbol, items: buttons)
        let config = ConfigDocument(barHeight: 40, groups: [group, PrebuiltGroups.mediaKeys], unused: [])
        let files = DraftFiles(files: [Self.file: try config.encoded()])
        let draft = makeDraft(files)
        #expect(draft.load(layer: nil, barWidth: 644))
        let model = try #require(draft.listModel)
        #expect(model.displayed.map(\.id) == ["a", "b", "c", "d", FunctionsRow.pinnedID])
        #expect(model.displayed.filter(\.isDimmed).isEmpty, "every button is drawn in an exactly full bar")
        #expect(draft.isDirty == false)
        #expect(draft.show(inventoryIndex: 0, at: 0) == false)
        #expect(draft.message == EditRefusalNote.fullBar)
        #expect(draft.isDirty == false, "a refused insert leaves the draft as it was")
        #expect(draft.hide("d"))
        #expect(draft.message == nil, "an applied edit clears the refusal")
        #expect(draft.isDirty)
    }

    /// Input: the default config loaded, and "esc" moved one place up, "f12" moved one place down, then "f2" moved
    /// one place up. Expected: the first two are refused with "That place is not on the bar." and leave the draft as
    /// it was; f2 then stands above f1, the message is cleared and `isDirty` is true. Why: an offset that lands off
    /// the list has no place on the bar. The pinned group switch row is not an item, so the last item has no place
    /// after it, and the first item has none before it.
    @Test("move by offset moves one place, and a place off the list is refused")
    func moveByOffset() throws {
        let draft = try loadedDraft()
        #expect(draft.move("esc", by: -1) == false)
        #expect(draft.message == EditRefusalNote.text(for: .invalidIndex))
        #expect(draft.isDirty == false)
        #expect(draft.move("f12", by: 1) == false)
        #expect(draft.message == EditRefusalNote.text(for: .invalidIndex))
        #expect(draft.isDirty == false)
        #expect(draft.move("f2", by: -1))
        let shown = try #require(draft.listModel).displayed.map(\.id)
        #expect(Array(shown.prefix(3)) == ["esc", "f2", "f1"])
        #expect(draft.message == nil, "an applied edit clears the refusal")
        #expect(draft.isDirty)
    }

    /// Input: the default config loaded, and "f1" moved to index 3, as a drag to that place asks for it. Expected:
    /// true, and the first four rows read esc, f2, f3, f1, so f1 stands after f3. Why: moving to a place counts the
    /// places the other items leave, so an item lifted out of the list and put back at index 3 lands after the item
    /// that was third before the lift.
    @Test("move to a place puts the item at that place among the items")
    func moveToManyPlace() throws {
        let draft = try loadedDraft()
        #expect(draft.move("f1", to: 3))
        let shown = try #require(draft.listModel).displayed.map(\.id)
        #expect(Array(shown.prefix(4)) == ["esc", "f2", "f3", "f1"])
        #expect(draft.isDirty)
    }

    /// Input: the default config loaded, f1 hidden, then `resetGroup()`. Expected: true, Displayed holds the 13
    /// function-key rows and the pinned row again, and `isDirty` is false. Why: Reset restores the prebuilt items of
    /// the shown group, and a hidden built-in is not kept in `unused`, so the draft is the prebuilt group again and
    /// is no longer a change.
    @Test("reset group puts the prebuilt items of the shown group back")
    func resetGroupRestoresThePrebuiltItems() throws {
        let draft = try loadedDraft()
        #expect(draft.hide("f1"))
        #expect(draft.resetGroup())
        let shown = try #require(draft.listModel).displayed.map(\.id)
        #expect(shown == Self.functionKeyIDs + [FunctionsRow.pinnedID])
        #expect(draft.isDirty == false)
        #expect(draft.message == nil)
    }

    /// Input: the default config loaded at 1200 points, f1 hidden, one refused move, which left a message, then
    /// `revert()`. Expected: `isDirty` is false, the shown group and the bar width are the ones the session had, and
    /// no message stands. Why: Revert throws the draft away and reads the file again, on the group and the width the
    /// tab was showing, which is what the Revert button promises.
    @Test("revert reads the file again on the same group and width")
    func revertReadsTheFileAgain() throws {
        let draft = try loadedDraft()
        #expect(draft.hide("f1"))
        #expect(draft.move("esc", by: -1) == false)
        #expect(draft.message != nil)
        draft.revert()
        #expect(draft.isDirty == false)
        #expect(draft.shownGroup == PrebuiltGroups.functionKeys.id)
        #expect(draft.session?.barWidth == Self.wideBar)
        #expect(draft.message == nil)
        let rows = try #require(draft.listModel).displayed.count
        #expect(rows == 14, "the file is read again, so the 13 rows and the pinned row are back")
    }

    /// Input: a draft that loaded nothing, asked for every edit, then a load and an unload; and a second draft whose
    /// file cannot be read, loaded and then unloaded. Expected: with nothing loaded every edit returns false and
    /// `onChange` never runs; a load and an unload each call `onChange` once; and an unload forgets the session, the
    /// message and the problem. Why: an edit with no draft has nothing to change, so it must say nothing happened and
    /// must not redraw the tab, while leaving the tab must clear what the tab showed.
    @Test("with no session every edit does nothing, and unload clears the draft, the message and the problem")
    func withoutASessionNothingHappens() throws {
        var changes = 0
        let fresh = makeDraft(DraftFiles())
        fresh.onChange = { changes += 1 }
        #expect(fresh.hide("f1") == false)
        #expect(fresh.show(inventoryIndex: 0, at: 0) == false)
        #expect(fresh.show(inventoryIndex: 0, after: "f2") == false)
        #expect(fresh.move("f1", to: 0) == false)
        #expect(fresh.move("f1", by: 1) == false)
        #expect(fresh.resetGroup() == false)
        #expect(fresh.showGroup(PrebuiltGroups.mediaKeys.id) == false)
        fresh.setBarWidth(Self.wideBar)
        fresh.revert()
        #expect(changes == 0, "an edit with nothing loaded changes nothing, so the tab is not redrawn")
        #expect(fresh.session == nil)
        #expect(fresh.listModel == nil)
        #expect(fresh.shownGroup == nil)
        #expect(fresh.isDirty == false)
        #expect(fresh.load(layer: nil, barWidth: Self.wideBar))
        #expect(changes == 1, "a load is one change")
        fresh.unload()
        #expect(fresh.session == nil)
        #expect(fresh.message == nil)
        #expect(fresh.problem == nil)
        #expect(changes == 2, "an unload is one change")

        let broken = makeDraft(DraftFiles(readError: DraftReadRefused()))
        #expect(broken.load(layer: nil, barWidth: Self.wideBar) == false)
        #expect(broken.problem != nil)
        broken.unload()
        #expect(broken.problem == nil, "leaving the tab forgets why the file could not be used")
    }

    /// Input: the default config loaded, then an applied hide, the same refused move twice, the same refused hide of
    /// the item that is gone twice, and an applied hide of f2. Expected: `onChange` runs once for the applied hide,
    /// once for the first refusal, whose message is new, and not at all for a repeat of a refusal whose message is the
    /// same; the applied hide of f2 runs once more. Why: the tab redraws on the notice, and a notice for a message it
    /// already shows, or for a draft that did not change, would redraw it for nothing.
    @Test("the change notice runs once per load, per applied edit and per refusal with a new message")
    func theChangeNoticeRunsOncePerChange() throws {
        let draft = try loadedDraft()
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.hide("f1"))
        #expect(changes == 1, "an applied edit is one change")
        #expect(draft.move("esc", by: -1) == false)
        #expect(changes == 2, "a refusal with a new message is one change")
        #expect(draft.move("esc", by: -1) == false)
        #expect(changes == 2, "the same refusal again shows the same message, so no change notice")
        #expect(draft.hide("f1") == false)
        #expect(changes == 3, "another refusal has another message, which is a change")
        #expect(draft.hide("f1") == false)
        #expect(changes == 3)
        #expect(draft.hide("f2"))
        #expect(draft.message == nil)
        #expect(changes == 4, "an applied edit clears the message and is one change")
    }

    /// Input: the default config loaded, f1 hidden, then the media-keys group shown, the function-key group shown
    /// again, and a group the config does not have. Expected: each shown group replaces both lists, the hidden f1
    /// stays out of the function-key group while the media keys are shown, so the draft is kept, and the unknown
    /// group is refused with the unknown group note, leaving the shown group and the session as they were. Why: the
    /// two lists follow the shown group, while the draft is the whole document, so a group the config does not have
    /// cannot be shown and an edit of another group is never lost by a switch.
    @Test("show group shows another group and keeps the draft, and an unknown group is refused")
    func showGroupShowsAnotherGroup() throws {
        let draft = try loadedDraft()
        #expect(draft.hide("f1"))
        #expect(draft.showGroup(PrebuiltGroups.mediaKeys.id))
        #expect(draft.shownGroup == PrebuiltGroups.mediaKeys.id)
        let media = try #require(draft.listModel).displayed.map(\.id)
        #expect(media == Self.mediaKeyIDs + [FunctionsRow.pinnedID])
        #expect(draft.isDirty, "showing another group keeps the edit of the first")
        #expect(draft.showGroup(PrebuiltGroups.functionKeys.id))
        let back = try #require(draft.listModel).displayed.map(\.id)
        #expect(back == Self.functionKeyIDs.filter { $0 != "f1" } + [FunctionsRow.pinnedID])
        let before = draft.session
        let unknown = try #require(GroupID("nowhere"))
        #expect(draft.showGroup(unknown) == false)
        #expect(draft.session == before, "a refused show leaves the session as it was")
        #expect(draft.shownGroup == PrebuiltGroups.functionKeys.id)
        #expect(draft.message == EditRefusalNote.text(for: .unknownGroup))
        #expect(draft.isDirty)
    }

    /// Input: the default config loaded at 1200 points, then the same width set again and 1000 points set. Expected:
    /// no row is marked at 1200, the same width calls `onChange` not at all, and 1000 points calls it once and marks
    /// the rows of f11 and f12 "Not shown: bar full" and dimmed, the only marked rows, while the pinned row is never
    /// marked. Why: the width decides which items the bar draws, so the marks of the rows follow it, and the pin takes
    /// its room from the same row. At 1000 points the room is 972 points. The 13 default buttons need 1050 with their
    /// gaps, the switch and the pin, and the 12 need 984, both past the room, while 11 need 918, which fits.
    @Test("a width that differs is told once, and the rows the bar drops are marked")
    func aChangedWidthIsTold() throws {
        let draft = try loadedDraft()
        var changes = 0
        draft.onChange = { changes += 1 }
        let wide = try #require(draft.listModel)
        #expect(wide.displayed.contains { $0.isDimmed } == false)
        draft.setBarWidth(Self.wideBar)
        #expect(changes == 0, "the same width gives the tab nothing new to draw")
        draft.setBarWidth(Self.narrowBar)
        #expect(changes == 1, "a width that differs is one change")
        #expect(draft.session?.barWidth == Self.narrowBar)
        let model = try #require(draft.listModel)
        #expect(model.displayed.filter(\.isDimmed).map(\.id) == ["f11", "f12"])
        let marked = try #require(model.displayed.first { $0.isDimmed })
        #expect(marked.detail == "Not shown: bar full")
        #expect(model.displayed.last?.isPinned == true)
        #expect(model.displayed.last?.isDimmed == false, "the pinned group switch row is never marked")
    }
}

/// The error a read raises when a test makes the reads of the draft's file fail.
private struct DraftReadRefused: Error {}

/// An in-memory config file for the draft tests: the bytes of each path in a dictionary, read from and written to,
/// so a load reads what the test put there and a later load reads it back. Every read throws `readError` when one is
/// set, as a file the folder will not open does.
private final class DraftFiles: ConfigFileAccess, @unchecked Sendable {
    /// The bytes of each file the test put here, by path.
    private var files: [URL: Data]
    /// The error every read throws, or nil when a read answers from `files`.
    private let readError: Error?

    init(files: [URL: Data] = [:], readError: Error? = nil) {
        self.files = files
        self.readError = readError
    }

    func read(_ url: URL) throws -> Data? {
        if let readError {
            throw readError
        }
        return files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        files[url] = data
    }
}
