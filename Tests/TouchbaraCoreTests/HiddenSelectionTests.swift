import Testing

@testable import TouchbaraCore

/// The selection of the Hidden list. The selection is kept by entry id. After a Show the entry that followed
/// in the drawn list is selected, else the one before it, else none. Headings are never selected.
@Suite("Hidden list selection")
struct HiddenSelectionTests {
    /// Input: the default list, with "safari" selected and still drawn. Expected: "safari" stays selected.
    /// Why: the selection is kept by entry id, so a redrawn list does not move it to another row.
    @Test("a selected entry the list still draws stays selected")
    func stillDrawnSelectionIsKept() throws {
        let rows = try HiddenFixtures.list().rows
        #expect(HiddenSelection.kept("safari", in: rows) == "safari")
    }

    /// Input: "safari" selected, and the list searched for "calc", which does not draw it. Expected: nothing
    /// is kept (nil). Why: a filter that removes the selected row leaves nothing selected, so no other row
    /// takes the selection by its position. The search then selects its first match.
    @Test("a filter that removes the selected row keeps nothing")
    func filteredOutSelectionIsNotKept() throws {
        let rows = try HiddenFixtures.list(query: "calc").rows
        #expect(HiddenSelection.kept("safari", in: rows) == nil)
    }

    /// Input: no selection (nil) in the default list. Expected: nil. Why: with nothing selected, nothing is kept.
    @Test("no selection stays no selection")
    func noSelectionStaysNone() throws {
        let rows = try HiddenFixtures.list().rows
        #expect(HiddenSelection.kept(nil, in: rows) == nil)
    }

    /// Input: the heading "Apps" given as the selection, and as the entry shown, in the default list.
    /// Expected: nil both times. Why: headings are never selected, and a heading is no row, so
    /// no selection can name one.
    @Test("a heading is never kept as the selection")
    func headingIsNeverSelected() throws {
        let rows = try HiddenFixtures.list().rows
        #expect(HiddenSelection.kept("Apps", in: rows) == nil)
        #expect(HiddenSelection.afterShowing("Apps", in: rows) == nil)
    }

    /// Input: the default list, with "keep-awake" shown (it leaves the list). Expected: "calculator", the
    /// entry that followed "keep-awake" in the drawn list. Why: after a Show the next entry is selected, so
    /// the user can place the next item without moving the selection by hand.
    @Test("after a Show the entry that followed it in the drawn list is selected")
    func nextEntryIsSelectedAfterAShow() throws {
        let rows = try HiddenFixtures.list().rows
        #expect(HiddenSelection.afterShowing("keep-awake", in: rows) == "calculator")
    }

    /// Input: the default list, with its last entry "safari" shown. Expected: "calculator", the entry before
    /// it. Why: when no entry follows the shown one, the one before it is selected.
    @Test("after a Show of the last entry the one before it is selected")
    func previousEntryIsSelectedWhenNoNextOne() throws {
        let rows = try HiddenFixtures.list().rows
        #expect(HiddenSelection.afterShowing("safari", in: rows) == "calculator")
    }

    /// Input: a list holding only "calculator", which is shown. Expected: nil. Why: when no other entry is
    /// left, nothing is selected.
    @Test("after a Show of the only entry nothing is selected")
    func onlyEntryLeavesNothingSelected() throws {
        let rows = try HiddenFixtures.list(query: "calc").rows
        #expect(HiddenSelection.afterShowing("calculator", in: rows) == nil)
    }

    /// Input: the three spacers as the search "always" draws them, with the middle one filtered out of the
    /// drawn list, and the first spacer shown. Expected: the last spacer, which followed it in the drawn
    /// list. Why: the next entry is the one drawn after the shown row, so a row the filter
    /// hid between them is skipped.
    @Test("the next entry is taken from the drawn list, so a filtered-out row is skipped")
    func nextEntryComesFromTheDrawnList() throws {
        let spacers = SpacerVariant.allCases.map(\.id)
        let drawn = try HiddenFixtures.list(query: "always").rows.filter { $0.id != spacers[1] }
        #expect(HiddenSelection.afterShowing(spacers[0], in: drawn) == spacers[2])
    }

    /// Input: the default list, and an id that no row has ("missing") shown. Expected: nil. Why: a Show of an
    /// entry the list does not draw selects nothing, so no stale id is kept.
    @Test("an id the list does not draw has no entry after it")
    func unknownIDHasNoNeighbour() throws {
        let rows = try HiddenFixtures.list().rows
        #expect(HiddenSelection.afterShowing("missing", in: rows) == nil)
    }
}
