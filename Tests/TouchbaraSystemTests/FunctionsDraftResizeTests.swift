import CoreGraphics
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The resize of the Settings > Functions tab draft (`FunctionsDraft.resize`), which the tab's width control writes
/// through the same `EditSession.resize` rule the Edit Bar drag uses. These tests cover an applied resize and its saved
/// width, the bar-full note of a refused one, the widest width the bar holds, Auto, a narrower width on a full bar, the
/// clamp to the kind's range, an item the shown group does not hold, a draft that is not loaded, and revert. They are
/// red until `FunctionsDraft.resize` exists: the System test target then does not compile.
@Suite("Functions tab draft: resize")
struct FunctionsDraftResizeTests {
    /// The config file of these tests, a path that no test creates on disk. It holds no symbolic link, so
    /// `ConfigLocation.editedFile` leaves it as it is and the fake file answers at exactly this path.
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// The bar width of the loaded drafts: 1200 points. The default function-key row, 13 buttons of 60 points with 14
    /// gaps of 6 points, the 148 point group switch and the 38 point pin take 1050 points, which with the two 14 point
    /// insets is 1078. So 122 points are free: f1 may grow to 8 units (170 points, 110 points more) but not to 9 units
    /// (192 points, 132 points more).
    static let wideBar: CGFloat = 1200

    /// The narrow bar: 1000 points, where the layout already drops f11 and f12, so the bar holds no more room.
    static let narrowBar: CGFloat = 1000

    /// A draft over the fake `files`, with a config owner that reads and writes the same fake file and holds the
    /// defaults while nothing has written it, the way the app builds both.
    private func makeDraft(_ files: ResizeFiles) -> FunctionsDraft {
        let owner = ConfigOwner(
            startup: ConfigStartup(config: .defaults, message: nil, note: nil, access: .open),
            configURL: Self.file, locate: { $0 }, access: files)
        return FunctionsDraft(fileURL: Self.file, access: files, owner: owner)
    }

    /// A draft loaded from the defaults in a fake file, on the function-key group at `width`, with the file it reads.
    private func loadedDraft(
        at width: CGFloat = Self.wideBar
    ) throws -> (draft: FunctionsDraft, files: ResizeFiles) {
        let files = ResizeFiles(files: [Self.file: try ConfigDocument.defaults.encoded()])
        let draft = makeDraft(files)
        #expect(draft.load(layer: PrebuiltGroups.functionKeys.id, barWidth: width))
        return (draft: draft, files: files)
    }

    /// The item `id` of the function-key group as the file holds it, read with the one parser the app reads with,
    /// or nil when the file cannot be read or holds no such item.
    private func savedItem(_ id: String, in files: ResizeFiles) -> BarItem? {
        guard
            let bytes = files.bytes(at: Self.file),
            case .document(let config) = ConfigParser.parse(bytes)
        else {
            return nil
        }
        return config.items(for: PrebuiltGroups.functionKeys.id)?.first { $0.id == id }
    }

    @Test("an applied resize is told once, makes the draft dirty and shows no note")
    func anAppliedResizeIsToldOnceAndMakesTheDraftDirty() throws {
        // Input: the defaults loaded at 1200 points, then f1 resized to 4 units, which is 82 points. Expected: true,
        // one change notice, `isDirty` true, f1 at 4 units and no message. Why: the tab redraws once for the applied
        // width, and the draft now differs from the file, so Save and Revert follow it.
        let (draft, _) = try loadedDraft()
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.resize("f1", units: 4))
        #expect(changes == 1, "an applied resize is one change")
        #expect(draft.isDirty)
        #expect(draft.session?.widthUnits(of: "f1") == 4)
        #expect(draft.message == nil)
    }

    @Test("a saved resize writes the width in points, and the file reads back that width")
    func aSavedResizeWritesTheWidthInPoints() throws {
        // Input: the defaults loaded at 1200 points, f1 resized to 4 units and then saved. Expected: `.written`, and
        // the file holds f1 with the explicit width of 4 units, which is 82 points. Why: the width the tab shows is the
        // width the bar draws once it is saved, so the file records the points the draft holds.
        let (draft, files) = try loadedDraft()
        #expect(draft.resize("f1", units: 4))
        #expect(draft.save() == .written)
        let item = try #require(savedItem("f1", in: files))
        #expect(item.explicitWidth == .fixed(82))
    }

    @Test("the widest width the bar holds is applied, and one unit more is refused with the bar-full note")
    func theWidestWidthTheBarHoldsIsAppliedAndOneUnitMoreIsRefused() throws {
        // Input: the defaults loaded at 1200 points, where f1 may grow to 8 units (170 points) and not to 9 units
        // (192 points). Expected: the widest answer of the bar for f1 is 8 units, 8 units is applied, and 9 units is
        // refused with the bar-full note. Why: the draft draws the same bar as Edit Bar, so the widest width it offers
        // is the widest the bar holds.
        let (draft, _) = try loadedDraft()
        #expect(draft.session?.maxUnits(for: "f1") == 8)
        #expect(draft.resize("f1", units: 8))
        #expect(draft.resize("f1", units: 9) == false)
        #expect(draft.message == EditRefusalNote.text(for: .barFull))
    }

    @Test("a refused resize shows the bar-full note once, and a repeat of it shows nothing new")
    func aRefusedResizeShowsTheBarFullNoteOnce() throws {
        // Input: the defaults loaded at 1200 points, f1 asked for 9 units twice. Expected: false both times, the
        // bar-full note as the message, one change notice for the first refusal and none for the repeat, and a draft
        // that is as it was: clean, with Save writing nothing. Why: a refusal says why nothing changed, and the tab
        // redraws once for a note it did not show before.
        let (draft, files) = try loadedDraft()
        var changes = 0
        draft.onChange = { changes += 1 }
        let before = draft.session
        #expect(draft.resize("f1", units: 9) == false)
        #expect(draft.message == EditRefusalNote.text(for: .barFull))
        #expect(changes == 1, "the first refusal shows its note, which is one change")
        #expect(draft.resize("f1", units: 9) == false)
        #expect(changes == 1, "the same refusal again shows the same note, so there is no change notice")
        #expect(draft.session == before, "a refused resize leaves the draft as it was")
        #expect(draft.isDirty == false)
        #expect(draft.save() == .unchanged)
        #expect(files.writes.isEmpty)
    }

    @Test("a narrower width is applied even on a bar that is already full")
    func aNarrowerWidthIsAppliedOnAFullBar() throws {
        // Input: the defaults loaded at 1000 points, where the layout already drops f11 and f12, and f1 resized from
        // its 3 units to 2 units, which is 38 points. Expected: true, no message, and f1 at 2 units. Why: a width not
        // larger than the one the item has is never refused, even when the bar has no room left.
        let (draft, _) = try loadedDraft(at: Self.narrowBar)
        #expect(draft.resize("f1", units: 2))
        #expect(draft.message == nil)
        #expect(draft.session?.widthUnits(of: "f1") == 2)
    }

    @Test("a resize below the kind's range writes the narrowest width of the range, and the file keeps it")
    func aResizeBelowTheRangeWritesTheNarrowestWidth() throws {
        // Input: the defaults loaded at 1200 points, f1 asked for 0 units on the 2 to 10 range of a button, then saved.
        // Expected: true, f1 at 2 units, which is 38 points, and the file holds that width. Why: a number is clamped
        // into the kind's range before it becomes a width, so no ask writes a width outside that range.
        let (draft, files) = try loadedDraft()
        #expect(draft.resize("f1", units: 0))
        #expect(draft.session?.widthUnits(of: "f1") == 2)
        #expect(draft.save() == .written)
        let item = try #require(savedItem("f1", in: files))
        #expect(item.explicitWidth == .fixed(38))
    }

    @Test("a number writes an explicit width even when it is the width the item already has")
    func aNumberWritesAnExplicitWidthEvenAtTheDefault() throws {
        // Input: the defaults loaded at 1200 points, where f1 is Auto at its default 3 units, which is 60 points,
        // resized to 3 units and saved. Expected: true, the draft is dirty, `.written`, and the file holds f1 with the
        // explicit 60 point width. Why: a number is always written as an explicit width, so the file records the choice
        // the user made and not only the default.
        let (draft, files) = try loadedDraft()
        #expect(draft.resize("f1", units: 3))
        #expect(draft.isDirty)
        #expect(draft.save() == .written)
        let item = try #require(savedItem("f1", in: files))
        #expect(item.explicitWidth == .fixed(60))
    }

    @Test("Auto takes the explicit width back out, and a draft that is back at the file is clean")
    func anAutoResizeTakesTheExplicitWidthBackOut() throws {
        // Input: the defaults loaded at 1200 points, f1 resized to 5 units and then to Auto. Expected: both true, f1 at
        // its default 3 units, `isDirty` false, and Save writing nothing: `.unchanged` and no write. Why: Auto is the
        // absence of an explicit width, so taking a resize back to Auto leaves no change to save.
        let (draft, files) = try loadedDraft()
        #expect(draft.resize("f1", units: 5))
        #expect(draft.resize("f1", units: nil))
        #expect(draft.session?.widthUnits(of: "f1") == 3)
        #expect(draft.isDirty == false)
        #expect(draft.save() == .unchanged)
        #expect(files.writes.isEmpty)
    }

    @Test("Auto after a saved width removes the width from the file, which is the defaults again")
    func anAutoResizeOfASavedWidthRemovesTheWidth() throws {
        // Input: the defaults loaded at 1200 points, f1 resized to 5 units and saved, then f1 taken back to Auto and
        // saved again. Expected: both saves `.written`, f1 holds no explicit width, and the file is the encoding of the
        // defaults again. Why: Auto writes no width key, so after the second save the file is the one the defaults
        // write, with no width left behind.
        let (draft, files) = try loadedDraft()
        #expect(draft.resize("f1", units: 5))
        #expect(draft.save() == .written)
        #expect(draft.resize("f1", units: nil))
        #expect(draft.isDirty)
        #expect(draft.save() == .written)
        let item = try #require(savedItem("f1", in: files))
        #expect(item.explicitWidth == nil)
        let defaults = try ConfigDocument.defaults.encoded()
        #expect(files.bytes(at: Self.file) == defaults)
    }

    @Test("an item the shown group does not hold is refused as unknown, and a repeat shows nothing new")
    func aResizeOfAnotherGroupsItemOrTheSwitchIsRefused() throws {
        // Input: the function-key group shown, asked to resize "previous", a media key of another group, the group
        // switch row (`FunctionsRow.pinnedID`) and an id no group holds. Expected: false each time, the unknown item
        // note as the message, one change notice for the first refusal and none for the repeats, and a draft that is
        // clean. Why: a resize changes only an item of the shown group, and the switch row is not an item, so none of
        // these can change the bar.
        let (draft, _) = try loadedDraft()
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.resize("previous", units: 4) == false)
        #expect(draft.resize(FunctionsRow.pinnedID, units: 4) == false)
        #expect(draft.resize("nowhere", units: 4) == false)
        #expect(draft.message == EditRefusalNote.text(for: .unknownItem))
        #expect(changes == 1, "the first refusal is one change and the repeats show the same note")
        #expect(draft.isDirty == false)
    }

    @Test("a resize with no draft loaded is refused and changes nothing")
    func aResizeWithNoDraftChangesNothing() {
        // Input: a draft that was never loaded, asked to resize f1 to 4 units. Expected: false, no session, no message,
        // no change notice and no write. Why: with nothing loaded there is no draft to change, so the tab shows nothing
        // for the edit, as it does for every other edit of the draft.
        let files = ResizeFiles()
        let draft = makeDraft(files)
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.resize("f1", units: 4) == false)
        #expect(draft.session == nil)
        #expect(draft.message == nil)
        #expect(changes == 0)
        #expect(files.writes.isEmpty)
    }

    @Test("revert after a resize reads the file's width back and is one change")
    func aRevertAfterAResizePutsTheFileWidthBack() throws {
        // Input: the defaults loaded at 1200 points, f1 resized to 4 units, then Revert. Expected: the draft is clean,
        // f1 is back at the 3 units the file holds, no message stands, and the revert is one change notice. Why: Revert
        // only reads the file again, so the tab's width goes back to what the file holds, as it does for every other
        // edit of the draft.
        let (draft, _) = try loadedDraft()
        #expect(draft.resize("f1", units: 4))
        var changes = 0
        draft.onChange = { changes += 1 }
        draft.revert()
        #expect(draft.isDirty == false)
        #expect(draft.session?.widthUnits(of: "f1") == 3)
        #expect(draft.message == nil)
        #expect(changes == 1, "a revert reloads the draft and is one change")
    }
}

/// An in-memory config file for the resize tests: the bytes of each path in a dictionary, read from and written to, so
/// a load reads what a test put there. It also counts its writes, so a test can tell a save that wrote from one that
/// wrote nothing.
private final class ResizeFiles: ConfigFileAccess, @unchecked Sendable {
    /// The bytes of each file the test put here, by path.
    private var files: [URL: Data]
    /// The paths of the writes the fake took, in order.
    private(set) var writes: [URL] = []

    init(files: [URL: Data] = [:]) {
        self.files = files
    }

    func read(_ url: URL) throws -> Data? {
        files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        files[url] = data
        writes.append(url)
    }

    /// The bytes of the file at `url`, or nil when there is no file there.
    func bytes(at url: URL) -> Data? {
        files[url]
    }
}
