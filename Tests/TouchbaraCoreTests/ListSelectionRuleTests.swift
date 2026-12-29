import Testing

@testable import TouchbaraCore

/// Where the selection of a Functions list goes when a button leaves it: the row that followed the deleted
/// one, else the one before it, and never the pinned group switch row, which is no item.
@Suite("List selection after a delete")
struct ListSelectionRuleTests {
    /// A row of a list with the id `id`, as the Functions list shows it.
    private static func row(_ id: String, pinned: Bool = false) -> FunctionsRow {
        FunctionsRow(
            id: id, title: id, symbol: nil, detail: "Button", isPinned: pinned, isDimmed: false,
            spacerWidth: nil)
    }

    /// Input: rows A, B, C and B, the selected row, deleted. Expected: index 1, which is C after the delete. Why: the
    /// row that followed takes the selection.
    @Test("the row that followed the deleted one takes the selection")
    func followingRowTakesTheSelection() {
        let rows = [Self.row("A"), Self.row("B"), Self.row("C")]
        #expect(ListSelectionRule.indexAfterRemoving(id: "B", selected: 1, in: rows) == 1)
    }

    /// Input: rows A, B, C with C, the last row, deleted. Expected: index 1, which is B. Why: no row follows, so the
    /// one
    /// before takes the selection.
    @Test("the row before takes the selection when no row follows")
    func previousRowTakesTheSelectionAtTheEnd() {
        let rows = [Self.row("A"), Self.row("B"), Self.row("C")]
        #expect(ListSelectionRule.indexAfterRemoving(id: "C", selected: 2, in: rows) == 1)
    }

    /// Input: rows A, B, C with A, the first row, deleted. Expected: index 0, which is B. Why: the row that followed
    /// is the first row left.
    @Test("the first row deleted leaves the next one at the top")
    func firstRowDeletedSelectsTheNewFirst() {
        let rows = [Self.row("A"), Self.row("B"), Self.row("C")]
        #expect(ListSelectionRule.indexAfterRemoving(id: "A", selected: 0, in: rows) == 0)
    }

    /// Input: rows A, B and the pinned group switch row, with B, the last item, deleted. Expected: index 0, which is A.
    /// Why: the pinned row is no item, so it never takes the selection.
    @Test("the pinned group switch row never takes the selection")
    func pinnedRowIsSkipped() {
        let rows = [Self.row("A"), Self.row("B"), Self.row(FunctionsRow.pinnedID, pinned: true)]
        #expect(ListSelectionRule.indexAfterRemoving(id: "B", selected: 1, in: rows) == 0)
    }

    /// Input: rows A and the pinned row, with A, the only item, deleted. Expected: nil. Why: nothing is left to select.
    @Test("nothing is selected when no item remains")
    func emptyListSelectsNothing() {
        let rows = [Self.row("A"), Self.row(FunctionsRow.pinnedID, pinned: true)]
        #expect(ListSelectionRule.indexAfterRemoving(id: "A", selected: 0, in: rows) == nil)
        #expect(ListSelectionRule.indexAfterRemoving(id: "A", selected: 0, in: [Self.row("A")]) == nil)
    }

    /// Input: the selected index names row A, but the id asked for is C. Expected: nil, and out-of-range selections
    /// give nil too. Why: the rule only moves a selection off the row that is deleted, so a mismatch leaves it alone.
    @Test("a selection that is not the deleted row, or is out of range, gives nil")
    func mismatchedOrOutOfRangeSelectionGivesNil() {
        let rows = [Self.row("A"), Self.row("B"), Self.row("C")]
        #expect(ListSelectionRule.indexAfterRemoving(id: "C", selected: 0, in: rows) == nil)
        #expect(ListSelectionRule.indexAfterRemoving(id: "C", selected: 5, in: rows) == nil)
    }
}
