import Testing

@testable import TouchbaraCore

/// The group id of `text`. A text that is not an id fails the test loudly and names it, so a typo in a test
/// id cannot pass quietly as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// The group ids of `texts`, in the order given.
private func groupIDs(_ texts: [String]) throws -> [GroupID] {
    try texts.map { try groupID($0) }
}

/// The group ids of a list with `count` groups, named `g1` to `gN` in the order of the list.
private func groupList(count: Int) throws -> [GroupID] {
    try groupIDs((1...count).map { "g\($0)" })
}

@Suite("The group the bar shows")
struct GroupModeStateVisibleTests {
    // Input: two groups, `a` and `b`, a state built with `a` selected. Expected: `a` selected, fn up and
    // `a` on screen. Why: a new state starts with fn up, so the bar shows the group it was built with.
    @Test("a new state has fn up and shows the group it was built with")
    func aNewStateHasFnUp() throws {
        let groups = try groupIDs(["a", "b"])
        let state = GroupModeState(selected: groups[0])
        #expect(state.selected == groups[0])
        #expect(state.isFnHeld == false)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
    }

    // Input: three groups with each of them selected in turn, fn up. Expected: the same group selected and
    // shown. Why: without fn the bar shows the selected group, so no group is hidden.
    @Test("with fn up the bar shows the selected group", arguments: [0, 1, 2])
    func fnUpShowsTheSelectedGroup(position: Int) throws {
        let groups = try groupIDs(["a", "b", "c"])
        let state = GroupModeState(selected: groups[position])
        #expect(state.effectiveSelected(in: groups) == groups[position], "\(position)")
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[position], "\(position)")
    }

    // Input: two groups, `a` selected, fn held. Expected: `b` on screen and `a` still selected. Why: fn
    // shows the next group while it is held, and only the user changes the selection.
    @Test("with two groups and fn held the bar shows the other group")
    func fnHeldShowsTheOtherGroup() throws {
        let groups = try groupIDs(["a", "b"])
        let state = GroupModeState(selected: groups[0], isFnHeld: true)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[1])
        #expect(state.selected == groups[0])
    }

    // Input: three groups, `c` (the last) selected, fn held. Expected: `a` (the first) on screen. Why: fn
    // wraps from the last group to the first, so the user can step forward through a list of any length.
    @Test("with fn held the bar wraps from the last group to the first")
    func fnHeldWrapsFromLastToFirst() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let state = GroupModeState(selected: groups[2], isFnHeld: true)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
    }

    // Input: eight groups with fn held, each of the eight selected in turn. Expected: the group after it on
    // screen, and the first group after the last. Why: fn steps forward one group in a list of any size.
    @Test("with fn held the bar shows the next group of eight", arguments: [0, 1, 2, 3, 4, 5, 6, 7])
    func fnHeldShowsTheNextGroupOfEight(position: Int) throws {
        let groups = try groupList(count: 8)
        let state = GroupModeState(selected: groups[position], isFnHeld: true)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[(position + 1) % 8], "\(position)")
    }

    // Input: one group and fn held, with that group or an unknown group selected. Expected: the one group
    // is the effective and the shown group both times. Why: with one group there is no next group.
    @Test("with one group fn does nothing and the bar shows that group")
    func fnWithOneGroupShowsThatGroup() throws {
        let groups = try groupIDs(["a"])
        let held = GroupModeState(selected: groups[0], isFnHeld: true)
        let removed = GroupModeState(selected: try groupID("gone"), isFnHeld: true)
        #expect(held.visible(in: groups, choice: .nextGroup) == groups[0])
        #expect(removed.effectiveSelected(in: groups) == groups[0])
        #expect(removed.visible(in: groups, choice: .nextGroup) == groups[0])
    }

    // Input: three groups, `b` selected, fn held and then released. Expected: `c` on screen while fn is
    // held and `b` after it, with `b` selected the whole time. Why: fn is a temporary layer, not a switch.
    @Test("releasing fn returns to the selected group and leaves it untouched")
    func releasingFnReturnsToTheSelectedGroup() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[1])
        state.setFnHeld(true)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[2])
        #expect(state.selected == groups[1])
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[1])
        #expect(state.selected == groups[1])
    }

    // Input: three groups and `gone`, which is not in the list, selected, fn up. Expected: the first group
    // `a` is shown and `gone` stays selected. Why: a removed group cannot be shown.
    @Test("a selected group that was removed falls to the first group with fn up")
    func removedSelectionFallsToTheFirstGroup() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let gone = try groupID("gone")
        let state = GroupModeState(selected: gone)
        #expect(state.effectiveSelected(in: groups) == groups[0])
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
        #expect(state.selected == gone)
    }

    // Input: three groups and `gone` selected, fn held. Expected: the effective group is the first and the
    // shown and next group is the second, `b`. Why: fn steps forward from the fallback group.
    @Test("a removed selected group with fn held shows the second group")
    func removedSelectionWithFnHeldShowsTheSecondGroup() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let gone = try groupID("gone")
        let state = GroupModeState(selected: gone, isFnHeld: true)
        #expect(state.effectiveSelected(in: groups) == groups[0])
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[1])
        #expect(state.nextGroup(in: groups) == groups[1])
        #expect(state.selected == gone)
    }

    // Input: an empty list with `a` selected, fn up and fn held. Expected: `a` is shown and there is no
    // next group both times. Why: with no groups the bar keeps showing what it was given.
    @Test("an empty list shows the selected group and has no next group")
    func emptyListShowsTheSelectedGroup() throws {
        var state = GroupModeState(selected: try groupID("a"))
        #expect(state.effectiveSelected(in: []) == state.selected)
        #expect(state.visible(in: [], choice: .nextGroup) == state.selected)
        #expect(state.nextGroup(in: []) == nil)
        state.setFnHeld(true)
        #expect(state.visible(in: [], choice: .nextGroup) == state.selected)
        #expect(state.nextGroup(in: []) == nil)
    }
}

@Suite("Where the switch button goes")
struct GroupModeStateNextGroupTests {
    // Input: one group, fn up and fn held. Expected: no next group both times. Why: with a single group the
    // bar has no switch button, so there is no group to switch to.
    @Test("with one group there is no next group")
    func oneGroupHasNoNextGroup() throws {
        let groups = try groupIDs(["a"])
        let fnUp = GroupModeState(selected: groups[0])
        let fnHeld = GroupModeState(selected: groups[0], isFnHeld: true)
        #expect(fnUp.nextGroup(in: groups) == nil)
        #expect(fnHeld.nextGroup(in: groups) == nil)
    }

    // Input: two groups with each of them selected. Expected: the other group. Why: the switch steps
    // forward and wraps, so with two groups it always goes to the other one.
    @Test("with two groups the switch goes to the other group", arguments: [0, 1])
    func twoGroupsSwitchToTheOtherGroup(position: Int) throws {
        let groups = try groupIDs(["a", "b"])
        let state = GroupModeState(selected: groups[position])
        #expect(state.nextGroup(in: groups) == groups[(position + 1) % 2], "\(position)")
    }

    // Input: three groups with each of them selected. Expected: the group after it, so `a` goes to `b` and
    // `c` to `a`. Why: the switch names the group the bar shows next, whatever the selected group is.
    @Test("the switch goes to the group after the selected one", arguments: [0, 1, 2])
    func nextGroupFollowsTheSelectedGroup(position: Int) throws {
        let groups = try groupIDs(["a", "b", "c"])
        let state = GroupModeState(selected: groups[position])
        #expect(state.nextGroup(in: groups) == groups[(position + 1) % 3], "\(position)")
    }

    // Input: three and eight groups with their last group selected. Expected: the first group. Why: the
    // switch wraps from the last group back to the first, so the list can always be walked forward.
    @Test("the switch wraps from the last group to the first", arguments: [3, 8])
    func nextGroupWrapsAtTheEnd(count: Int) throws {
        let groups = try groupList(count: count)
        let state = GroupModeState(selected: groups[count - 1])
        #expect(state.nextGroup(in: groups) == groups[0], "\(count)")
    }

    // Input: two, three and eight groups with every group selected, fn up and fn held. Expected: the same
    // next group both times. Why: the switch never depends on fn.
    @Test("the next group does not depend on fn", arguments: [2, 3, 8])
    func nextGroupIgnoresFn(count: Int) throws {
        let groups = try groupList(count: count)
        for position in 0..<count {
            let fnUp = GroupModeState(selected: groups[position])
            let fnHeld = GroupModeState(selected: groups[position], isFnHeld: true)
            let expected = groups[(position + 1) % count]
            #expect(fnUp.nextGroup(in: groups) == expected, "\(position)")
            #expect(fnHeld.nextGroup(in: groups) == expected, "\(position)")
        }
    }

    // Input: three groups and `gone`, which is not in the list, selected, fn up and fn held. Expected: `b`,
    // the group after the first. Why: the switch follows the effective group.
    @Test("with a removed selected group the switch goes to the group after the first")
    func nextGroupAfterARemovedSelection() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: try groupID("gone"))
        #expect(state.nextGroup(in: groups) == groups[1])
        state.setFnHeld(true)
        #expect(state.nextGroup(in: groups) == groups[1])
    }
}

@Suite("Showing a group whatever fn is doing")
struct GroupModeStateShowTests {
    // Input: three groups, `a` selected, fn up, show `c`. Expected: `c` selected and on screen, fn still
    // up. Why: with fn up nothing has to be kept, so showing a group selects it.
    @Test("with fn up, showing a group selects it")
    func showWithFnUpSelectsTheGroup() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.show(groups[2], in: groups, choice: .nextGroup)
        #expect(state.selected == groups[2])
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[2])
        #expect(state.isFnHeld == false)
    }

    // Input: two groups, fn held, show `b`. Expected: `b` on screen and `a` selected. Why: `b` is the group
    // fn shows, so the selection is the group fn steps forward from, as the old two layer state did it.
    @Test("with two groups and fn held, showing a group selects the group before it")
    func showWithFnHeldSelectsTheGroupBefore() throws {
        let groups = try groupIDs(["a", "b"])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.show(groups[1], in: groups, choice: .nextGroup)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[1])
        #expect(state.selected == groups[0])
    }

    // Input: two groups, fn held, show `a` (the first). Expected: `a` on screen and `b` selected. Why: the
    // group before the first is the last, so releasing fn returns to `b` and the switch shows `a` again.
    @Test("with fn held, showing the first group selects the last group")
    func showTheFirstGroupSelectsTheLast() throws {
        let groups = try groupIDs(["a", "b"])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.show(groups[0], in: groups, choice: .nextGroup)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
        #expect(state.selected == groups[1])
    }

    // Input: three groups, fn held, each of the three shown in turn. Expected: the shown group on screen
    // and the group before it selected. Why: `show` makes its group the one on screen.
    @Test("with fn held, showing a group of three selects the group before it", arguments: [0, 1, 2])
    func showInThreeGroups(position: Int) throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.show(groups[position], in: groups, choice: .nextGroup)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[position], "\(position)")
        #expect(state.selected == groups[(position + 2) % 3], "\(position)")
    }

    // Input: one group, fn held, show that group. Expected: it selected and on screen. Why: with one group
    // there is no group before it, so `show` selects it and fn shows that same group.
    @Test("with one group, showing that group selects it")
    func showWithOneGroupSelectsIt() throws {
        let groups = try groupIDs(["a"])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.show(groups[0], in: groups, choice: .nextGroup)
        #expect(state.selected == groups[0])
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
    }

    // Input: three groups, `a` selected, fn up, show `gone`, which is not in the list. Expected: the state
    // is unchanged and `a` stays on screen. Why: an unknown id must not move the bar.
    @Test("showing a group that is not in the list changes nothing with fn up")
    func showUnknownGroupWithFnUpChangesNothing() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let gone = try groupID("gone")
        var state = GroupModeState(selected: groups[0])
        let before = state
        state.show(gone, in: groups, choice: .nextGroup)
        #expect(state == before)
        #expect(state == GroupModeState(selected: groups[0]))
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
    }

    // Input: three groups, `a` selected, fn held, show `gone`, which is not in the list. Expected: the
    // state is unchanged, `b` stays on screen. Why: an unknown id is ignored whatever fn does.
    @Test("showing a group that is not in the list changes nothing with fn held")
    func showUnknownGroupWithFnHeldChangesNothing() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let gone = try groupID("gone")
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        let before = state
        state.show(gone, in: groups, choice: .nextGroup)
        #expect(state == before)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[1])
        #expect(state.selected == groups[0])
    }

    // Input: an empty list with `a` selected, fn up, show `a`. Expected: the whole state is unchanged. Why:
    // with no groups the shown id is never in the list, so `show` refuses it.
    @Test("showing a group with an empty list changes nothing")
    func showWithAnEmptyListChangesNothing() throws {
        let first = try groupID("a")
        var state = GroupModeState(selected: first)
        let before = state
        state.show(first, in: [], choice: .nextGroup)
        #expect(state == before)
        #expect(state.visible(in: [], choice: .nextGroup) == state.selected)
    }
}

@Suite("Changing the selected group and fn")
struct GroupModeStateChangeTests {
    // Input: three groups, `a` selected, fn up, select `c`. Expected: `c` selected and on screen. Why: the
    // switch and the menu select a group, and without fn the bar shows it at once.
    @Test("selecting a group with fn up selects it and shows it")
    func selectWithFnUpShowsTheGroup() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[2])
        #expect(state.selected == groups[2])
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[2])
    }

    // Input: three groups, `a` selected, fn held, select `c`. Expected: `c` selected, `a` on screen, fn
    // still held. Why: the swap follows the new selection, and `select` touches only the group.
    @Test("selecting a group with fn held keeps the swap relative to the new selection")
    func selectWithFnHeldKeepsTheSwap() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.select(groups[2])
        #expect(state.selected == groups[2])
        #expect(state.isFnHeld == true)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
    }

    // Input: three groups, `b` selected, fn up, then hold fn. Expected: `c` on screen, `b` selected and fn
    // held. Why: fn changes what the bar shows and never the selection.
    @Test("holding fn changes the shown group and not the selection")
    func setFnHeldChangesOnlyFn() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[1])
        state.setFnHeld(true)
        #expect(state.isFnHeld == true)
        #expect(state.selected == groups[1])
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[2])
    }

    // Input: three groups, `c` selected, and one fn state set twice. Expected: fn is that state and `c`
    // stays selected, with the first group shown when fn is held. Why: a repeat must change nothing.
    @Test("repeating the same fn state changes nothing", arguments: [true, false])
    func repeatedFnStateIsIdempotent(held: Bool) throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[2])
        state.setFnHeld(held)
        state.setFnHeld(held)
        #expect(state.isFnHeld == held)
        #expect(state.selected == groups[2])
        #expect(state.visible(in: groups, choice: .nextGroup) == (held ? groups[0] : groups[2]), "\(held)")
    }

    // Input: two states built the same way, and two that differ in one field. Expected: the first pair is
    // equal and the others are not. Why: equality compares both fields.
    @Test("equality compares the group and fn")
    func equalityComparesTheGroupAndFn() throws {
        let groups = try groupIDs(["a", "b"])
        let state = GroupModeState(selected: groups[0], isFnHeld: false)
        #expect(state == GroupModeState(selected: groups[0], isFnHeld: false))
        #expect(state != GroupModeState(selected: groups[0], isFnHeld: true))
        #expect(state != GroupModeState(selected: groups[1], isFnHeld: false))
    }
}
