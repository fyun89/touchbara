import Foundation
import Testing

@testable import TouchbaraCore

/// Where the focused row of the list sits once rows go in one save. Input: the index the focused row had before any row
/// went, and the indexes of the rows that went, both counted before any row went. Expected: the index the focused row
/// has in the list that is left. Why: a row above the focused one that goes too moves the focused row up by one, so the
/// focus must be set at the index the focused row has once the rows above it have gone.
@Suite("Where the focused row of the list sits once rows go in one save")
struct AppChoiceListFocusIndexTests {
    /// Input: the third row is focused and no row goes. Expected: index 2. Why: with nothing removed, the focused row
    /// keeps its index.
    @Test("a focused row keeps its index when no row goes")
    func noRowGoingKeepsTheIndex() {
        #expect(AppChoiceListFocus.index(of: 2, afterRemoving: IndexSet()) == 2)
    }

    /// Input: the second row is focused and the fourth row goes. Expected: index 1. Why: a row below the focused
    /// one that goes does not move it.
    @Test("a row below the focused row going does not move it")
    func aRowBelowGoingKeepsTheIndex() {
        #expect(AppChoiceListFocus.index(of: 1, afterRemoving: IndexSet(integer: 3)) == 1)
    }

    /// Input: the third row is focused and the first row goes. Expected: index 1. Why: the row above it that went lets
    /// the focused row move up by one.
    @Test("a row above the focused row going moves it up by one")
    func aRowAboveGoingMovesTheIndexUpByOne() {
        #expect(AppChoiceListFocus.index(of: 2, afterRemoving: IndexSet(integer: 0)) == 1)
    }

    /// Input: the fourth row is focused and the first two rows go. Expected: index 1. Why: every row above the focused
    /// one that goes moves it up by one, so two rows above it that go move it up by two.
    @Test("every row above the focused row that goes moves it up by one")
    func severalRowsAboveGoingMoveTheIndexUpByEachOne() {
        #expect(AppChoiceListFocus.index(of: 3, afterRemoving: IndexSet([0, 1])) == 1)
    }

    /// Input: the second row is focused, and it goes with the first row, which is above it. Expected: index 0, the row
    /// that moved up into the place of the focused row. Why: this is the case where the focus went one row too far when
    /// the row above it left in the same save.
    @Test("the focused row going with a row above it focuses the row that moved into its place")
    func theFocusedRowGoingWithARowAboveItFocusesTheRowThatMovedIn() {
        #expect(AppChoiceListFocus.index(of: 1, afterRemoving: IndexSet([0, 1])) == 0)
    }

    /// Input: five rows, the third one focused, and the first, the third and the fourth go, so two rows are left.
    /// Expected: index 1, the second of the two rows left, which is the first row after the focused one that stays.
    /// Why: rows below the focused one that go do not change where the focus lands.
    @Test("rows below the focused row going do not change where the focus lands")
    func rowsBelowTheFocusedRowGoingDoNotChangeWhereItLands() {
        #expect(AppChoiceListFocus.index(of: 2, afterRemoving: IndexSet([0, 2, 3])) == 1)
    }

    /// Input: three rows, the third one focused, and the first and the third go, so one row is left. Expected: index 1,
    /// one past the last row left, and the row rule then focuses the row before the focused one. Why: the focus index
    /// can pass the end of the list when the focused row was the last, so the row rule must clamp it to the row before.
    @Test("a last row going with a row above it leaves an index the row rule clamps to the row before")
    func aLastRowGoingWithARowAboveItFocusesTheRowBeforeIt() {
        #expect(AppChoiceListFocus.index(of: 2, afterRemoving: IndexSet([0, 2])) == 1)
        #expect(AppChoiceListFocus.row(afterRemoving: 1, rowsLeft: 1) == 0)
    }
}
