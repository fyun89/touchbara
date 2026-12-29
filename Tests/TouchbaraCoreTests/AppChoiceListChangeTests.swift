import Foundation
import Testing

@testable import TouchbaraCore

/// Bundle ids that the list tests name, in the order the list shows them.
private let first = "com.example.first"
private let second = "com.example.second"
private let third = "com.example.third"

/// How the list "Apps with their own choice" changes from the rows it shows to the rows the model holds now, by bundle
/// id. Only rows that go are animated away, so a removal fades out, and any other change reloads the list.
@Suite("How the list changes from the rows it shows to the rows the model holds")
struct AppChoiceListChangeTests {
    /// Input: the same three rows in the same order. Expected: `.unchanged`. Why: the cells are updated in place, and
    /// nothing is animated.
    @Test("the same rows in the same order are unchanged")
    func theSameRowsAreUnchanged() {
        let rows = [first, second, third]
        #expect(AppChoiceListChange.between(shown: rows, current: rows) == .unchanged)
    }

    /// Input: three rows, and the middle one gone. Expected: `.removed` with the index of the middle row. Why: the list
    /// fades that one row out and keeps the others where they are.
    @Test("a row that goes is removed at its index")
    func aRowThatGoesIsRemoved() {
        let change = AppChoiceListChange.between(shown: [first, second, third], current: [first, third])
        #expect(change == .removed(IndexSet(integer: 1)))
    }

    /// Input: three rows, and the first and the last gone. Expected: `.removed` with the indexes 0 and 2. Why: several
    /// rows can leave in one write, and each one is taken out at its own index.
    @Test("several rows that go are removed at their indexes")
    func severalRowsThatGoAreRemoved() {
        let change = AppChoiceListChange.between(shown: [first, second, third], current: [second])
        #expect(change == .removed(IndexSet([0, 2])))
    }

    /// Input: two rows, and both gone. Expected: `.removed` with both indexes. Why: when the last choice goes, the rows
    /// fade out and the empty text takes their place.
    @Test("every row that goes is removed, and the list may empty")
    func everyRowThatGoesIsRemoved() {
        let change = AppChoiceListChange.between(shown: [first, second], current: [])
        #expect(change == .removed(IndexSet([0, 1])))
    }

    /// Input: one row, and a second row added. Expected: `.reloaded`. Why: a new row is not a removal, so the list
    /// reloads and shows it without an animation.
    @Test("a row that is added reloads the list")
    func aRowThatIsAddedReloadsTheList() {
        #expect(AppChoiceListChange.between(shown: [first], current: [first, second]) == .reloaded)
    }

    /// Input: two rows that swap places. Expected: `.reloaded`. Why: the new rows are not the old ones with some taken
    /// out, so the list reloads in the new order.
    @Test("rows that change their order reload the list")
    func rowsThatChangeOrderReloadTheList() {
        #expect(AppChoiceListChange.between(shown: [first, second], current: [second, first]) == .reloaded)
    }

    /// Input: an empty list, and one row shown now. Expected: `.reloaded`. Why: the first row of an empty list has no
    /// place to fade in from, so the list reloads.
    @Test("a first row in an empty list reloads the list")
    func aFirstRowInAnEmptyListReloadsTheList() {
        #expect(AppChoiceListChange.between(shown: [], current: [first]) == .reloaded)
    }

    /// Input: an empty list, and still no row. Expected: `.unchanged`. Why: nothing changed, so there is nothing to
    /// animate or reload.
    @Test("an empty list that stays empty is unchanged")
    func anEmptyListThatStaysEmptyIsUnchanged() {
        #expect(AppChoiceListChange.between(shown: [], current: []) == .unchanged)
    }
}

/// Where the focus goes when a row of the list goes: the row that moves up into its place, or the row before it
/// when it was the last one, and nothing when no row is left.
@Suite("Where the focus goes when a row of the list goes")
struct AppChoiceListFocusTests {
    /// Input: the first of three rows goes, so two are left. Expected: row 0, the row that moved up. Why: the next row
    /// takes the focus.
    @Test("the first row going focuses the row that moved up into its place")
    func theFirstRowGoingFocusesTheNextRow() {
        #expect(AppChoiceListFocus.row(afterRemoving: 0, rowsLeft: 2) == 0)
    }

    /// Input: the middle of three rows goes, so two are left. Expected: row 1, the row that moved up. Why: the
    /// same rule holds for any row that is not the last.
    @Test("a middle row going focuses the row that moved up into its place")
    func aMiddleRowGoingFocusesTheNextRow() {
        #expect(AppChoiceListFocus.row(afterRemoving: 1, rowsLeft: 2) == 1)
    }

    /// Input: the last of three rows goes, so two are left. Expected: row 1, the row before it. Why: no row follows it
    /// to take the focus, so the row before it does.
    @Test("the last row going focuses the row before it")
    func theLastRowGoingFocusesThePreviousRow() {
        #expect(AppChoiceListFocus.row(afterRemoving: 2, rowsLeft: 2) == 1)
    }

    /// Input: the only row goes, so none is left. Expected: nil. Why: with no row left, the focus goes to the control
    /// before the list instead.
    @Test("no row left focuses nothing in the list")
    func noRowLeftFocusesNothingInTheList() {
        #expect(AppChoiceListFocus.row(afterRemoving: 0, rowsLeft: 0) == nil)
    }
}
