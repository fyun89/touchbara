import Testing

@testable import TouchbaraCore

/// The two shipped groups in the order the bar lists them, with their ids from `PrebuiltGroups`.
private let functionKeys = PrebuiltGroups.functionKeys.id
private let mediaKeys = PrebuiltGroups.mediaKeys.id
private let groups = [functionKeys, mediaKeys]

/// Showing a group when edit mode ends, with two groups. This is the two-group case of the show rules that
/// GroupModeStateShowTests in GroupModeStateTests.swift states for any number of groups.
@Suite("Showing a group when edit mode ends, with two groups")
struct GroupModeStateTwoGroupShowTests {
    // Input: function keys selected, fn up, show media keys. Expected: media keys on screen and selected. Why: with
    // fn up, showing a group selects it, so the bar shows what was asked for.
    @Test("without fn, the shown group is the selected group")
    func showsTheGroupWithoutFn() {
        var state = GroupModeState(selected: functionKeys, isFnHeld: false)
        state.show(mediaKeys, in: groups, choice: .nextGroup)
        #expect(state.visible(in: groups, choice: .nextGroup) == mediaKeys)
        #expect(state.selected == mediaKeys)
    }

    // Input: function keys selected, fn held, show media keys. Expected: media keys on screen and function keys
    // selected. Why: with fn held the selection is the group before the shown one, so fn still steps to media keys.
    @Test("with fn held, the shown group is on screen, so the selected group is the other one")
    func showsTheGroupWithFnHeld() {
        var state = GroupModeState(selected: functionKeys, isFnHeld: true)
        state.show(mediaKeys, in: groups, choice: .nextGroup)
        #expect(state.visible(in: groups, choice: .nextGroup) == mediaKeys)
        #expect(state.selected == functionKeys)
    }

    // Input: function keys selected, fn held, show function keys. Expected: function keys on screen and media keys
    // selected. Why: the group before function keys is media keys, the last of two, so the selection wraps.
    @Test("with fn held, showing function keys selects media keys")
    func showsFunctionKeysWithFnHeld() {
        var state = GroupModeState(selected: functionKeys, isFnHeld: true)
        state.show(functionKeys, in: groups, choice: .nextGroup)
        #expect(state.visible(in: groups, choice: .nextGroup) == functionKeys)
        #expect(state.selected == mediaKeys)
    }
}
