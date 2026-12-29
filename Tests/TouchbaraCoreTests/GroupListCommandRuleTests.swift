import Testing

@testable import TouchbaraCore

/// The answers of `GroupListCommandRule`: where a Move Up or Move Down lands, and whether a committed name changes
/// the group. Each test states its input, the expected answer and why.
@Suite("Group list commands")
struct GroupListCommandRuleTests {
    /// Move Up of the middle one of three groups lands it one place earlier.
    /// Input: index 1 of 3, Move Up. Expected: 0. Why: a move is one place among the groups.
    @Test("Move Up of a middle group lands one place earlier")
    func moveUpOfAMiddleGroupLandsOnePlaceEarlier() {
        #expect(GroupListCommandRule.moveTarget(.moveUp, from: 1, count: 3) == 0)
    }

    /// Move Down of the middle one of three groups lands it one place later.
    /// Input: index 1 of 3, Move Down. Expected: 2. Why: the mirror of Move Up.
    @Test("Move Down of a middle group lands one place later")
    func moveDownOfAMiddleGroupLandsOnePlaceLater() {
        #expect(GroupListCommandRule.moveTarget(.moveDown, from: 1, count: 3) == 2)
    }

    /// Move Up of the first group has no place above it, so the answer is nil and the list does nothing.
    /// Input: index 0 of 3, Move Up. Expected: nil. Why: a silent no-op, not a refusal with a note.
    @Test("Move Up of the first group is no move")
    func moveUpOfTheFirstGroupIsNoMove() {
        #expect(GroupListCommandRule.moveTarget(.moveUp, from: 0, count: 3) == nil)
    }

    /// Move Down of the last group has no place below it, so the answer is nil.
    /// Input: index 2 of 3, Move Down. Expected: nil. Why: a silent no-op, not a refusal with a note.
    @Test("Move Down of the last group is no move")
    func moveDownOfTheLastGroupIsNoMove() {
        #expect(GroupListCommandRule.moveTarget(.moveDown, from: 2, count: 3) == nil)
    }

    /// A single group cannot move either way, since it is both the first and the last.
    /// Input: index 0 of 1, Move Up and then Move Down. Expected: nil both times. Why: no place exists.
    @Test("a single group cannot move either way")
    func aSingleGroupCannotMoveEitherWay() {
        #expect(GroupListCommandRule.moveTarget(.moveUp, from: 0, count: 1) == nil)
        #expect(GroupListCommandRule.moveTarget(.moveDown, from: 0, count: 1) == nil)
    }

    /// An index that names no group of the list has no move.
    /// Input: index 3 of 3 with Move Down, index -1 of 3 with Move Up, index 0 of 0 with Move Down. Expected: nil
    /// each. Why: the rule never answers with a place a group cannot take.
    @Test("an index outside the list has no move")
    func anIndexOutsideTheListHasNoMove() {
        #expect(GroupListCommandRule.moveTarget(.moveDown, from: 3, count: 3) == nil)
        #expect(GroupListCommandRule.moveTarget(.moveUp, from: -1, count: 3) == nil)
        #expect(GroupListCommandRule.moveTarget(.moveDown, from: 0, count: 0) == nil)
    }

    /// Rename and Remove are not moves, so they never give a target.
    /// Input: index 1 of 3 with Rename and with Remove. Expected: nil both times. Why: only Move Up and Move Down
    /// move a group.
    @Test("Rename and Remove are not moves")
    func renameAndRemoveAreNotMoves() {
        #expect(GroupListCommandRule.moveTarget(.rename, from: 1, count: 3) == nil)
        #expect(GroupListCommandRule.moveTarget(.remove, from: 1, count: 3) == nil)
    }

    /// A committed name that differs from the group's name changes the group.
    /// Input: "Coding" committed for a group now called "Media". Expected: true. Why: the draft must store it.
    @Test("a new name changes the group")
    func aNewNameChangesTheGroup() {
        #expect(GroupListCommandRule.renameChanges(current: "Media", to: "Coding") == true)
    }

    /// A name that differs only in case still changes the stored name.
    /// Input: "coding" committed for a group now called "Coding". Expected: true. Why: the group keeps the spelling the
    /// user typed, so the draft must take it.
    @Test("a name that differs only in case changes the group")
    func aCaseOnlyNameChangeChangesTheGroup() {
        #expect(GroupListCommandRule.renameChanges(current: "Coding", to: "coding") == true)
    }

    /// A committed name equal to the group's own name is no change.
    /// Input: "Coding" committed for a group already called "Coding". Expected: false. Why: an unchanged name must not
    /// touch the draft or clear the message it shows.
    @Test("an unchanged name is no change")
    func anUnchangedNameIsNoChange() {
        #expect(GroupListCommandRule.renameChanges(current: "Coding", to: "Coding") == false)
    }
}
