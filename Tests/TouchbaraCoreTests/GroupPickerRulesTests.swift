import Foundation
import Testing

@testable import TouchbaraCore

/// The rules that decide whether the group picker may open, whether it is open to the user at all, and when
/// an open picker gives up. Every test passes the second it means as a plain number, so no test waits.
@Suite("The rules of the group picker")
struct GroupPickerRulesTests {
    /// Input: `GroupPicker.holdDuration` and `GroupPicker.idleTimeout`. Expected: 0.4 seconds for the hold
    /// and 5 seconds of no input. Why: a short hold is a tap on the bar and must not open the picker, and
    /// the picker gives up once the user has stopped touching the bar for the whole idle time.
    @Test("the picker waits for a short hold and gives up after five idle seconds")
    func thePickerWaitsForAShortHoldAndGivesUpAfterFiveIdleSeconds() {
        #expect(GroupPicker.holdDuration == 0.4)
        #expect(GroupPicker.idleTimeout == 5)
    }

    /// Input: 0, 1 and 2 groups, then 3 and 8 groups. Expected: `false` for the three small counts and
    /// `true` for 3 and for 8. Why: with fewer than three groups there is nothing to choose between, so the
    /// bar hides the picker, and every count up to the most groups a config holds keeps it.
    @Test("the picker is available from three groups on")
    func thePickerIsAvailableFromThreeGroupsOn() {
        for count in [0, 1, 2] {
            #expect(
                GroupPicker.isAvailable(groupCount: count) == false, "too few groups: \(count)")
        }
        for count in [3, 8] {
            #expect(GroupPicker.isAvailable(groupCount: count) == true, "enough groups: \(count)")
        }
    }

    /// Input: 3 groups with fn up and no editing. Expected: `true`. Why: three groups are enough to choose
    /// between, and neither fn nor the edit bar is in the way.
    @Test("three groups with fn up and no editing open the picker")
    func threeGroupsWithFnUpAndNoEditingOpenThePicker() {
        #expect(GroupPicker.canOpen(groupCount: 3, isFnHeld: false, isEditing: false) == true)
    }

    /// Input: 8 groups with fn up and no editing. Expected: `true`. Why: eight groups is inside the limit, so a
    /// config of that size still opens the picker. Sixteen is checked in GroupLimitSixteenTests.
    @Test("eight groups with fn up and no editing open the picker")
    func eightGroupsWithFnUpAndNoEditingOpenThePicker() {
        #expect(GroupPicker.canOpen(groupCount: 8, isFnHeld: false, isEditing: false) == true)
    }

    /// Input: 2 groups with fn up and no editing. Expected: `false`. Why: two groups are not enough to
    /// choose between, so the picker stays closed, and a hold is asked for only when the picker may open.
    @Test("two groups do not open the picker even with fn up and no editing")
    func twoGroupsDoNotOpenThePickerEvenWithFnUpAndNoEditing() {
        #expect(GroupPicker.canOpen(groupCount: 2, isFnHeld: false, isEditing: false) == false)
    }

    /// Input: 3 groups with fn held and no editing. Expected: `false`. Why: fn is showing the next group,
    /// so the same hold has something else to do and must not open the picker.
    @Test("fn held refuses the picker")
    func fnHeldRefusesThePicker() {
        #expect(GroupPicker.canOpen(groupCount: 3, isFnHeld: true, isEditing: false) == false)
    }

    /// Input: 3 groups with fn up and the Edit Bar open. Expected: `false`. Why: the user is working in the
    /// bar, so a picker drawn over it would take the press away from the field being edited.
    @Test("editing refuses the picker")
    func editingRefusesThePicker() {
        #expect(GroupPicker.canOpen(groupCount: 3, isFnHeld: false, isEditing: true) == false)
    }

    /// Input: 3 groups with fn held and the Edit Bar open. Expected: `false`. Why: either of the two
    /// refuses on its own, so both together refuse as well.
    @Test("fn held and editing together refuse the picker")
    func fnHeldAndEditingTogetherRefuseThePicker() {
        #expect(GroupPicker.canOpen(groupCount: 3, isFnHeld: true, isEditing: true) == false)
    }

    /// Input: 0, 1 and 2 groups with every mix of fn held and editing. Expected: `false` every time. Why:
    /// a group count that does not allow the picker refuses whatever fn and editing say, since there is
    /// nothing to choose between.
    @Test("a group count that is too few refuses whatever fn and editing say")
    func aGroupCountThatIsTooFewRefusesWhateverFnAndEditingSay() {
        for count in [0, 1, 2] {
            for isFnHeld in [true, false] {
                for isEditing in [true, false] {
                    #expect(
                        GroupPicker.canOpen(
                            groupCount: count, isFnHeld: isFnHeld, isEditing: isEditing
                        ) == false, "too few groups: \(count), fn \(isFnHeld), editing \(isEditing)")
                }
            }
        }
    }

    /// Input: `hasExpired` with `lastInput` 100 and `now` 100, 104.9, 105 and 500. Expected: `false` at 100
    /// and at 104.9, then `true` at 105 and at 500. Why: the picker closes once the idle time has passed
    /// since the last input, and the second of the limit itself is already expired.
    @Test("the picker is expired once five seconds have passed since the last input")
    func thePickerIsExpiredOnceFiveSecondsHavePassedSinceTheLastInput() {
        let lastInput: TimeInterval = 100
        #expect(GroupPicker.hasExpired(lastInput: lastInput, now: 100) == false)
        #expect(GroupPicker.hasExpired(lastInput: lastInput, now: 104.9) == false)
        #expect(GroupPicker.hasExpired(lastInput: lastInput, now: 105) == true)
        #expect(GroupPicker.hasExpired(lastInput: lastInput, now: 500) == true)
    }

    /// Input: `hasExpired` with `lastInput` 1000 and `now` 990, a clock earlier than the last input.
    /// Expected: `false`. Why: a clock that went back or that was started later never expires the picker,
    /// so a stale reading cannot close it on its own.
    @Test("a clock earlier than the last input does not expire the picker")
    func aClockEarlierThanTheLastInputDoesNotExpireThePicker() {
        #expect(GroupPicker.hasExpired(lastInput: 1000, now: 990) == false)
    }

    /// Input: `hasExpired` with `lastInput` 103 and `now` 105, then at 108. Expected: `false` at 105 and
    /// `true` at 108. Why: the limit is measured from the last input and not from a fixed second, so a
    /// later input buys the picker a later deadline.
    @Test("the limit is measured from the last input")
    func theLimitIsMeasuredFromTheLastInput() {
        #expect(GroupPicker.hasExpired(lastInput: 103, now: 105) == false)
        #expect(GroupPicker.hasExpired(lastInput: 103, now: 108) == true)
    }
}
