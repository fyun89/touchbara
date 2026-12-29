import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The ids of the default function-key items in bar order: esc, then f1 to f12.
private let functionKeyIDs = ["esc"] + (1...12).map { "f\($0)" }
/// The ids of the media-keys items, in the order the inventory offers them on the function-key group.
private let mediaKeyIDs = [
    "previous", "play", "next", "volume", "mute", "keep-awake", "safari", "calculator"
]
/// The symbols of those media-keys items, in the same order. It is typed as optionals, because a row's
/// symbol is optional.
private let mediaKeySymbols: [String?] = [
    "backward.fill", "playpause.fill", "forward.fill", "speaker.wave.2.fill", "speaker.slash.fill",
    "sun.max", "safari", "function"
]
/// The detail of those media-keys items, in the same order: buttons, a slider, toggles, then the two built-in app
/// buttons, which say the app they open.
private let mediaKeyDetails = [
    "Button", "Button", "Button", "Slider", "Toggle", "Toggle", "Opens Safari", "Opens Calculator"
]
/// A title of exactly 60 characters, longer than any bar tile can show.
private let longTitle = "The title of a button that no bar tile could ever show whole"
/// The detail texts of the four buttons at 328 points: the first is drawn, the last three are not, and the
/// pinned switch row says it is always last.
private let narrowWidthDetails = [
    "Sends A", "Not shown: bar full", "Not shown: bar full", "Not shown: bar full", "Always last"
]

/// The default config with the function-key group shown on a 1200 point bar, the width most tests use: the
/// 13 default buttons and the group switch fit, so nothing is dropped there.
private func defaultsOnFunctionKeys() throws -> EditSession {
    try EditFixtures.session(ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
}

/// The pinned group switch row: the row a bar with two or more groups draws after its last item. It is not an
/// item, so a test builds it by hand to say what the model must end `displayed` with.
private func pinnedRow() -> FunctionsRow {
    FunctionsRow(
        id: FunctionsRow.pinnedID, title: "Next group", symbol: "lock.fill", detail: "Always last",
        isPinned: true, isDimmed: false, spacerWidth: nil)
}

/// The rows of the two lists of the Functions tab: Displayed is the shown group in bar order and ends with
/// the pinned group switch row when the config has two or more groups, and Hidden is the inventory, with the
/// three spacer entries first. A row says what the view draws: the title or the id, the symbol, the kind
/// text, the width of a spacer, and the marks of the bar: "Always last" on the switch, and "Not shown: bar
/// full" with a dim on every item the layout drops at the width the session uses.
@Suite("Functions list rows")
struct FunctionsListModelTests {
    /// Input: the default config, with the function-key group shown on a 1200 point bar. Expected: the
    /// displayed ids are esc, f1 to f12 in bar order and then the pinned row, whose title is "Next group",
    /// whose symbol is "lock.fill", whose detail is "Always last", which is pinned, not dimmed and has no
    /// spacer width. Why: Displayed lists the shown group in bar order, and the bar draws the group switch
    /// after the last item when the config has two or more groups.
    @Test("displayed rows follow bar order and end with the pinned group switch row")
    func displayedRowsFollowBarOrder() throws {
        let session = try defaultsOnFunctionKeys()
        let model = FunctionsListModel(session: session)
        #expect(model.displayed.map(\.id) == functionKeyIDs + [FunctionsRow.pinnedID])
        #expect(model.displayed.last == pinnedRow())
        #expect(model.displayed.filter(\.isPinned).count == 1)
    }

    /// Input: the default config with the media-keys group shown. Expected: the row of "previous" shows the
    /// title "previous", the symbol "backward.fill" and the kind text "Button"; the row of "mute" shows
    /// "Mute" and "Toggle"; the row of "volume" shows the kind text "Slider". Why: a row shows the item's
    /// title, or the id when the title is empty, and the kind in its secondary-colour detail.
    @Test("a row shows the title, and the id when the title is empty")
    func rowsShowTheTitleOrTheID() throws {
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.mediaKeys.id, width: 1200)
        let model = FunctionsListModel(session: session)
        let previous = try #require(model.displayed.first { $0.id == "previous" })
        #expect(previous.title == "previous")
        #expect(previous.symbol == "backward.fill")
        #expect(previous.detail == "Button")
        let mute = try #require(model.displayed.first { $0.id == "mute" })
        #expect(mute.title == "Mute")
        #expect(mute.detail == "Toggle")
        let volume = try #require(model.displayed.first { $0.id == "volume" })
        #expect(volume.title == "volume")
        #expect(volume.detail == "Slider")
    }

    /// Input: a config with one group only, the function-key group, shown at 1200 points. Expected: the 13
    /// rows esc and f1 to f12, and no pinned row. Why: the bar draws the group switch only with two or more
    /// groups, so a bar of one group has no switch row to pin.
    @Test("a config with one group has no pinned row")
    func singleGroupHasNoPinnedRow() throws {
        let config = ConfigDocument(barHeight: 40, groups: [PrebuiltGroups.functionKeys], unused: [])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let model = FunctionsListModel(session: session)
        #expect(model.displayed.map(\.id) == functionKeyIDs)
        #expect(model.displayed.filter(\.isPinned).isEmpty)
    }

    /// Input: the default config with the function-key group shown. Expected: Hidden starts with the three
    /// spacer rows, titled "Spacer", "Wide Spacer" and "Extra Wide Spacer", each with the kind text "Always"
    /// and the spacer widths 16, 60 and 126 points, and the eight media-keys items follow them in the
    /// inventory order, with their symbols and kind texts. No Hidden row is pinned or dimmed. Why: the three
    /// spacers lead the inventory and are never used up, so they always read "Always", and the offered items
    /// follow them in `EditInventory` order.
    @Test("hidden leads with the three spacers, then the offered items in inventory order")
    func hiddenLeadsWithTheThreeSpacers() throws {
        let session = try defaultsOnFunctionKeys()
        let model = FunctionsListModel(session: session)
        let spacers = model.hidden.prefix(3)
        #expect(spacers.map(\.id) == ["spacer", "spacer-wide", "spacer-extra-wide"])
        #expect(spacers.map(\.title) == ["Spacer", "Wide Spacer", "Extra Wide Spacer"])
        #expect(spacers.map(\.detail) == ["Always", "Always", "Always"])
        #expect(spacers.compactMap(\.spacerWidth) == [16, 60, 126])
        #expect(spacers.allSatisfy { $0.symbol == nil })
        #expect(model.hidden.count == session.inventory.count)
        #expect(model.hidden.dropFirst(3).map(\.id) == mediaKeyIDs)
        #expect(model.hidden.dropFirst(3).map(\.symbol) == mediaKeySymbols)
        #expect(model.hidden.dropFirst(3).map(\.detail) == mediaKeyDetails)
        #expect(model.hidden.allSatisfy { !$0.isPinned && !$0.isDimmed })
    }

    /// Input: a stored spacer with a hand-edited width of 40 points on the shown group, beside a 100 point
    /// button. Expected: its Displayed row is titled "Spacer, 40 pt", says the kind text "Spacer", carries
    /// the spacer width 40 and has no symbol; the three spacer entries still lead Hidden, and the stored
    /// spacer is not offered there. Why: no spacer variant is 40 points wide, so the title names the width,
    /// and only the three spacer entries stand for spacers in Hidden.
    @Test("a stored spacer with a hand-edited width is named by that width")
    func storedSpacerRowIsNamedByItsWidth() throws {
        let gap = EditFixtures.withWidth(EditFixtures.spacer("gap"), 40)
        let config = EditFixtures.config(functionKeys: [gap, EditFixtures.button("a")])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let model = FunctionsListModel(session: session)
        let row = try #require(model.displayed.first { $0.id == "gap" })
        #expect(row.title == "Spacer, 40 pt")
        #expect(row.detail == "Spacer")
        #expect(row.spacerWidth == CGFloat(40))
        #expect(row.symbol == nil)
        #expect(row.isDimmed == false)
        #expect(model.hidden.prefix(3).map(\.title) == ["Spacer", "Wide Spacer", "Extra Wide Spacer"])
        #expect(!model.hidden.contains { $0.id == "gap" })
    }

    /// Input: a button whose title has 60 characters, and a session whose shown group holds no item at all.
    /// Expected: the long title stays whole in the row's title, and the empty group gives one row only, the
    /// pinned switch row. Why: the model never cuts text, the view truncates a long title, and the pinned row
    /// stands even when the group is empty.
    @Test("a long title is kept whole, and an empty group shows only the pinned row")
    func longTitleAndEmptyGroup() throws {
        let config = EditFixtures.config(functionKeys: [EditFixtures.button("long", title: longTitle)])
        let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let model = FunctionsListModel(session: session)
        #expect(longTitle.count == 60)
        #expect(model.displayed.map(\.title) == [longTitle, "Next group"])
        let empty = try EditFixtures.session(
            EditFixtures.config(functionKeys: []), layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(FunctionsListModel(session: empty).displayed == [pinnedRow()])
    }

    /// Input: four 100 point buttons at 328 points, with the 148 point group switch counted, so the room is
    /// 300 points (328 less two 14 point insets). Expected: only the first button is drawn, so the rows of b,
    /// c and d say "Not shown: bar full" and are dimmed, the first row is not, and the pinned row is never
    /// dimmed. Why: the layout drops items from the end: 148 plus two gaps is 160, which leaves room for one
    /// 100 point button only (248 with one gap, 354 with two), so three items drop.
    @Test("at a narrow width the last displayed rows are marked as not shown and dimmed")
    func droppedRowsAreMarkedAtANarrowWidth() throws {
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()),
            layer: PrebuiltGroups.functionKeys.id, width: 328)
        let model = FunctionsListModel(session: session)
        #expect(EditFixtures.droppedCount(session.items, width: 328) == 3)
        #expect(model.displayed.map(\.id) == ["a", "b", "c", "d", FunctionsRow.pinnedID])
        #expect(model.displayed.map(\.isDimmed) == [false, true, true, true, false])
        #expect(model.displayed.map(\.detail) == narrowWidthDetails)
    }

    /// Input: the default config on a 1034 point bar, the width the default row fills exactly: 13 buttons of
    /// 60, 13 gaps of 6, the 148 point group switch and two 14 point insets. Expected: 14 rows and no dimmed
    /// row. Why: the row fits, so the bar drops nothing and no Displayed row carries the "Not shown" mark.
    @Test("nothing is dimmed when the row fits the bar")
    func nothingIsDimmedWhenTheRowFits() throws {
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id,
            width: EditFixtures.fullFunctionKeysWidth)
        let model = FunctionsListModel(session: session)
        #expect(model.displayed.count == 14)
        #expect(model.displayed.contains { $0.isDimmed } == false)
    }

    /// Input: the default config with the function-key group shown, and f1 removed from the draft. Expected:
    /// f1 leaves Displayed, and Hidden offers the built-in f1 again, once, after the three spacers, titled
    /// "F1" with the kind text "Button". Why: a removed built-in is never kept in `unused`, and the inventory
    /// offers the built-in definitions again, so a removed built-in comes back as an offer.
    @Test("the model follows the draft: a removed row leaves Displayed and the built-in is offered again")
    func modelFollowsTheDraft() throws {
        var session = try defaultsOnFunctionKeys()
        session.remove("f1")
        let model = FunctionsListModel(session: session)
        #expect(model.displayed.map(\.id) == (["esc"] + (2...12).map { "f\($0)" }) + [FunctionsRow.pinnedID])
        #expect(model.hidden.prefix(3).map(\.title) == ["Spacer", "Wide Spacer", "Extra Wide Spacer"])
        let index = try #require(model.hidden.firstIndex { $0.id == "f1" })
        #expect(index >= 3)
        let offered = model.hidden[index]
        #expect(offered.title == "F1")
        #expect(offered.detail == "Button")
        #expect(model.hidden.filter { $0.id == "f1" }.count == 1)
    }

    /// Input: two sessions of the same default config, and a third one with f1 removed. Expected: the two
    /// equal sessions give equal models, while the edited one gives a different model. Why: the model reads
    /// the draft every time it is built, so equality follows the draft and is not an accident of one build.
    @Test("equal sessions give equal models, and an edited session gives a different model")
    func equalSessionsGiveEqualModels() throws {
        let first = try defaultsOnFunctionKeys()
        let second = try defaultsOnFunctionKeys()
        #expect(FunctionsListModel(session: first) == FunctionsListModel(session: second))
        var edited = second
        edited.remove("f1")
        #expect(FunctionsListModel(session: second) != FunctionsListModel(session: edited))
    }
}
