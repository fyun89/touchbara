import Testing

@testable import TouchbaraCore

/// The two shipped groups in the order the bar lists them. Their ids come from `PrebuiltGroups`, as the other tests
/// that name the shipped groups take them.
private let functionKeys = PrebuiltGroups.functionKeys.id
private let mediaKeys = PrebuiltGroups.mediaKeys.id
private let groups = [functionKeys, mediaKeys]

@Suite("Group state with two groups")
struct GroupModeStateTwoGroupTests {
    // Input: a new state built with function keys selected, fn up. Expected: function keys selected, fn up and on
    // screen. Why: a new state shows the group it was built with, which is the first group of the shipped config.
    @Test("a new state shows the function key group")
    func startsOnFunctionKeys() {
        let state = GroupModeState(selected: functionKeys)
        #expect(state.selected == functionKeys)
        #expect(state.visible(in: groups, choice: .nextGroup) == functionKeys)
        #expect(state.isFnHeld == false)
    }

    // Input: function keys selected, then media keys selected, fn up. Expected: media keys selected and on screen.
    // Why: selecting a group with fn up shows it at once.
    @Test("selecting a group shows it")
    func selectingShowsGroup() {
        var state = GroupModeState(selected: functionKeys)
        state.select(mediaKeys)
        #expect(state.selected == mediaKeys)
        #expect(state.visible(in: groups, choice: .nextGroup) == mediaKeys)
    }

    // Input: function keys selected, fn held and then released. Expected: media keys on screen while fn is held,
    // and function keys on screen again after release, with function keys selected the whole time. Why: fn shows the
    // next group while it is held and never changes the selection.
    @Test("holding fn on function keys shows media keys, and releasing returns to function keys")
    func fnSwapsFunctionKeysToMediaKeys() {
        var state = GroupModeState(selected: functionKeys)
        state.setFnHeld(true)
        #expect(state.visible(in: groups, choice: .nextGroup) == mediaKeys)
        #expect(state.selected == functionKeys)
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: .nextGroup) == functionKeys)
    }

    // Input: media keys selected, fn held and then released. Expected: function keys on screen while fn is held,
    // since the group after the last one wraps to the first, and media keys on screen after release. Why: the swap
    // works from either group.
    @Test("holding fn on media keys shows function keys")
    func fnSwapsMediaKeysToFunctionKeys() {
        var state = GroupModeState(selected: mediaKeys)
        state.setFnHeld(true)
        #expect(state.visible(in: groups, choice: .nextGroup) == functionKeys)
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: .nextGroup) == mediaKeys)
    }

    // Input: function keys selected, fn held, then media keys selected while fn is still held. Expected: function keys
    // on screen and media keys selected. Why: the swap stays relative to the selected group, so it follows a new
    // selection.
    @Test("switching while fn is held keeps the swap relative to the selected group")
    func switchingWhileFnHeld() {
        var state = GroupModeState(selected: functionKeys)
        state.setFnHeld(true)
        state.select(mediaKeys)
        #expect(state.visible(in: groups, choice: .nextGroup) == functionKeys)
        #expect(state.selected == mediaKeys)
    }

    // Input: fn held twice, then released twice. Expected: media keys on screen while held and function keys after
    // release, with each repeat changing nothing. Why: a repeated fn state is the same state.
    @Test("repeating the same fn state changes nothing")
    func repeatedFnStateIsIdempotent() {
        var state = GroupModeState(selected: functionKeys)
        state.setFnHeld(true)
        state.setFnHeld(true)
        #expect(state.visible(in: groups, choice: .nextGroup) == mediaKeys)
        state.setFnHeld(false)
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: .nextGroup) == functionKeys)
    }
}
