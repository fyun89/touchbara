import Testing

@testable import TouchbaraCore

/// The selection a list keeps when it is drawn again, for any row that can be selected. An item of Displayed
/// and an entry of Hidden are both such rows, and a row with no selectable id, such as a heading or a
/// message, keeps nothing.
@Suite("Selection kept by the selectable rows of a list")
struct HiddenSelectionRowsTests {
    /// A drawn row with a given selectable id, standing in for an item or an entry row.
    private struct StubRow: SelectableListRow {
        let selectableID: String?
    }

    /// Input: the selection "b", and drawn rows with no id followed by a row with the id "b". Expected: "b"
    /// is kept. Why: the row that holds the id is still drawn, wherever it now stands, so
    /// the selection stays on it.
    @Test("a selection is kept when a selectable row with its id is still drawn")
    func selectionIsKeptByID() {
        let rows = [StubRow(selectableID: nil), StubRow(selectableID: "b")]
        #expect(HiddenSelection.keptEntry("b", in: rows) == "b")
    }

    /// Input: the selection "b" with only a row that has no selectable id drawn, and no selection at all with
    /// a row "b" drawn. Expected: nothing is kept in either case. Why: a heading or a message has no id, so
    /// no selection can keep one, and an empty selection keeps nothing.
    @Test("a row with no selectable id keeps nothing, and no selection keeps nothing")
    func rowsWithoutAnIDKeepNothing() {
        #expect(HiddenSelection.keptEntry("b", in: [StubRow(selectableID: nil)]) == nil)
        #expect(HiddenSelection.keptEntry(nil, in: [StubRow(selectableID: "b")]) == nil)
    }
}
