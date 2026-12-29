import Testing

@testable import TouchbaraCore

/// The kind column of a Functions row: what the row is and, for a row the bar draws, how wide its item is, as in
/// "Button, 4 units". The accessible label names the row and then says the same words the column shows.
@Suite("Functions row kind column")
struct FunctionsRowKindColumnTests {
    /// Input: a Displayed button row "Safari" with the detail "Button" and the width text "4 units". Expected: the
    /// kind column reads "Button, 4 units", and the accessible label reads "Safari, Button, 4 units". Why: the column
    /// names how wide the item is in the words the width control uses, and VoiceOver reads the words the row shows.
    @Test("a row with width text reads its kind and its units")
    func aRowWithWidthTextReadsItsKindAndItsUnits() {
        let row = FunctionsRow(
            id: "safari", title: "Safari", symbol: nil, detail: "Button", isPinned: false, isDimmed: false,
            spacerWidth: nil, widthText: "4 units")
        #expect(row.kindColumnText == "Button, 4 units")
        #expect(row.accessibleLabel == "Safari, Button, 4 units")
    }

    /// Input: a dropped row with the detail "Not shown: bar full", the pinned switch row "Always last", a Hidden
    /// button "Button" and a Hidden spacer "Always", none with width text. Expected: the kind column reads the
    /// detail alone for each of the four. Why: the bar draws none of these rows at the width the session uses, so
    /// none of them has units to say, and a row never reads a width it does not have.
    @Test("a row with no width text reads its detail alone")
    func aRowWithNoWidthTextReadsItsDetailAlone() {
        let rows = [
            FunctionsRow(
                id: "wide", title: "Wide", symbol: nil, detail: "Not shown: bar full", isPinned: false,
                isDimmed: true, spacerWidth: nil),
            FunctionsRow(
                id: "group-switch", title: "Next group", symbol: "lock.fill", detail: "Always last",
                isPinned: true, isDimmed: false, spacerWidth: nil),
            FunctionsRow(
                id: "safari", title: "Safari", symbol: nil, detail: "Button", isPinned: false,
                isDimmed: false, spacerWidth: nil),
            FunctionsRow(
                id: "spacer", title: "Spacer", symbol: nil, detail: "Always", isPinned: false,
                isDimmed: false, spacerWidth: 16)
        ]
        #expect(rows.map(\.kindColumnText) == ["Not shown: bar full", "Always last", "Button", "Always"])
    }

    /// Input: a 1200 point bar with the built-in Esc key at 82 points, which is 4 units, an Auto slider "vol" which is
    /// 11 units, and an Auto spacer "gap" which is 1 unit, in bar order. Expected: the Displayed rows read
    /// "Button, 4 units", "Slider, 11 units" and "Spacer, 1 unit". Why: the model fills the width text of every row the
    /// bar draws, so the kind column of each row follows its item's width, and a resize reaches the words. Esc is a
    /// built-in, so it keeps the word "Button" and the expectation is unchanged by the builder's detail rule.
    @Test("the displayed rows of a bar read their kind and their units")
    func theDisplayedRowsOfABarReadTheirKindAndTheirUnits() throws {
        let config = EditFixtures.config(
            functionKeys: [
                BarItem(
                    id: "esc", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc",
                    width: .fixed(82)),
                BarItem(id: "vol", kind: .slider(.outputVolume)),
                EditFixtures.spacer("gap")
            ])
        let session = try EditFixtures.session(config, width: 1200)
        let rows = FunctionsListModel(session: session).displayed.filter { !$0.isPinned }
        #expect(rows.map(\.kindColumnText) == ["Button, 4 units", "Slider, 11 units", "Spacer, 1 unit"])
    }
}
