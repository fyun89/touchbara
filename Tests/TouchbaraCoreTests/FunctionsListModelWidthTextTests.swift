import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The width text a Functions row shows: the units of the item behind the row, in the words a resize bar
/// uses. Only the rows a bar draws carry it, so a dropped row, the pinned group switch row and every row the
/// popup offers show none.
@Suite("Functions rows width text")
struct FunctionsListModelWidthTextTests {
    /// Input: the default config with the function-key group shown on a 1200 point bar, where the 13 buttons
    /// of 60 points all fit and nothing is dropped. Expected: every Displayed item row shows "3 units", the
    /// pinned group switch row shows nil, and every Hidden row shows nil. Why: each default button is the 60
    /// point default width, which is 3 grid units, and the pinned row is not an item, so it has no units, and
    /// an entry the popup offers is not on the bar, so it has none either.
    @Test("every displayed item row shows its units, and the pinned and hidden rows show none")
    func everyDisplayedItemRowShowsItsUnits() throws {
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        let model = FunctionsListModel(session: session)
        let items = model.displayed.filter { !$0.isPinned }
        #expect(items.count == 13, "the default function-key group holds 13 buttons")
        #expect(items.allSatisfy { $0.widthText == "3 units" })
        #expect(items.allSatisfy { !$0.isDimmed }, "the 1200 point bar drops nothing")
        let pinned = try #require(model.displayed.first { $0.isPinned })
        #expect(pinned.widthText == nil)
        #expect(model.hidden.allSatisfy { $0.widthText == nil })
    }

    /// Input: an Auto spacer, an Auto slider, a 40 point button and a 100 point button in bar order on a
    /// 1200 point bar. Expected: the width texts "1 unit", "11 units", "2 units" and "5 units", and the
    /// detail texts "Spacer", "Slider", "Sends A" and "Sends A", the last two being user-built keystrokes of
    /// key code 0. Why: the units are the widths the items ask for read back on the grid, so an Auto
    /// spacer answers the one unit of 16 points, an Auto slider the 11 units of its 240 point preferred width,
    /// and hand-set widths the units they really are, while the detail still says what the item is.
    @Test("a row shows the units of the width its item asks for, and keeps its detail")
    func aRowShowsTheUnitsOfTheWidthItsItemAsksFor() throws {
        let config = EditFixtures.config(
            functionKeys: [
                EditFixtures.spacer("gap"), BarItem(id: "vol", kind: .slider(.outputVolume)),
                EditFixtures.button("narrow", width: 40), EditFixtures.button("wide", width: 100)
            ])
        let session = try EditFixtures.session(config, width: 1200)
        let model = FunctionsListModel(session: session)
        let rows = model.displayed.filter { !$0.isPinned }
        #expect(rows.map(\.id) == ["gap", "vol", "narrow", "wide"])
        #expect(rows.map(\.widthText) == ["1 unit", "11 units", "2 units", "5 units"])
        #expect(rows.map(\.detail) == ["Spacer", "Slider", "Sends A", "Sends A"])
    }

    /// Input: four 100 point buttons on a 328 point bar, where the 148 point group switch leaves room for the
    /// first button alone, so the other three are dropped and dimmed. Expected: the row of "a" shows
    /// "5 units" and is not dimmed, and the three dropped rows say "Not shown: bar full" and show no width
    /// text. Why: 100 points read back as the 5 units of 106 points, and a row the bar drops shows no units,
    /// since the bar draws the item nowhere at the width the session uses.
    @Test("a dropped row shows no width text")
    func aDroppedRowShowsNoWidthText() throws {
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()),
            layer: PrebuiltGroups.functionKeys.id, width: 328)
        let model = FunctionsListModel(session: session)
        let drawn = try #require(model.displayed.first { $0.id == "a" })
        #expect(drawn.isDimmed == false)
        #expect(drawn.detail == "Sends A")
        #expect(drawn.widthText == "5 units")
        let dropped = model.displayed.filter { $0.isDimmed }
        #expect(dropped.map(\.id) == ["b", "c", "d"])
        #expect(dropped.allSatisfy { $0.detail == "Not shown: bar full" })
        #expect(dropped.allSatisfy { $0.widthText == nil })
    }

    /// Input: one row built with the seven argument init, which names the id, the title, the symbol, the
    /// detail, the three marks and the spacer width, and the same row built with `widthText: nil` spelled
    /// out. Expected: the seven argument row shows no width text, and the two rows are equal. Why: the new
    /// property is last in the init and holds a default, so a caller that names seven arguments still
    /// compiles, and the row it builds is the row with no units, which is what a row that shows none has.
    @Test("the seven argument init leaves the width text empty")
    func theSevenArgumentInitLeavesTheWidthTextEmpty() {
        let counted = FunctionsRow(
            id: "a", title: "A", symbol: nil, detail: "Button", isPinned: false, isDimmed: false,
            spacerWidth: nil)
        let spelledOut = FunctionsRow(
            id: "a", title: "A", symbol: nil, detail: "Button", isPinned: false, isDimmed: false,
            spacerWidth: nil, widthText: nil)
        #expect(counted.widthText == nil)
        #expect(counted == spelledOut)
    }

    /// Input: a config with one button "a" at a fixed 60 points on a 1200 point bar, with "a" resized to
    /// 5 units, and the model built from the session after the resize. Expected: the row of "a" shows
    /// "5 units". Why: the model reads the draft every time it is built, so a resize reaches the width text
    /// at once, and 5 units are 104 points, which the row reads back as 5 units.
    @Test("the width text follows the draft")
    func theWidthTextFollowsTheDraft() throws {
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [EditFixtures.button("a", width: 60)]), width: 1200)
        #expect(session.resize("a", units: 5) == .applied)
        let model = FunctionsListModel(session: session)
        let row = try #require(model.displayed.first { $0.id == "a" })
        #expect(row.widthText == "5 units")
    }
}
