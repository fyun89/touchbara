import Testing

@testable import TouchbaraCore

/// The group id of `text`. A text that is not an id fails the test loudly and names it, so a typo in a test
/// id cannot pass quietly as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// While fn is held a tap on the on-bar group switch changes nothing, so the state names whether it takes
/// such a tap now.
@Suite("Whether a tap on the on-bar group switch is accepted")
struct GroupModeSwitchPressTests {
    // Input: a new state built with `a` selected, so fn is up. Expected: `acceptsSwitchPress` is true. Why:
    // with fn up the bar has nothing else to do with a tap, so the switch takes it.
    @Test("a new state with fn up accepts a switch press")
    func aNewStateWithFnUpAcceptsASwitchPress() throws {
        let state = GroupModeState(selected: try groupID("a"))
        #expect(state.acceptsSwitchPress == true)
        #expect(state.isFnHeld == false)
    }

    // Input: a state built with `a` selected and fn held. Expected: `acceptsSwitchPress` is false. Why:
    // while fn is held the bar is showing the next group, so a tap on the switch has nothing to act on.
    @Test("with fn held the switch press is not accepted")
    func withFnHeldTheSwitchPressIsNotAccepted() throws {
        let state = GroupModeState(selected: try groupID("a"), isFnHeld: true)
        #expect(state.acceptsSwitchPress == false)
        #expect(state.isFnHeld == true)
    }

    // Input: a state that starts with fn up, then fn held, then fn released. Expected: the press is
    // accepted, then refused while fn is held, then accepted once more. Why: the rule follows fn, so
    // releasing fn opens the switch again.
    @Test("releasing fn accepts the switch press again")
    func releasingFnAcceptsTheSwitchPressAgain() throws {
        var state = GroupModeState(selected: try groupID("a"))
        #expect(state.acceptsSwitchPress == true)
        state.setFnHeld(true)
        #expect(state.acceptsSwitchPress == false)
        state.setFnHeld(false)
        #expect(state.acceptsSwitchPress == true)
    }

    // Input: `a` selected with fn up and with fn held, and then `select(b)` on each. Expected: `true`
    // stays true and `false` stays false. Why: `select` only moves the selection, and the rule reads fn
    // alone, so choosing a group never turns a press on or off.
    @Test("selecting a group does not change whether a press is accepted")
    func selectingAGroupDoesNotTurnAPressOnOrOff() throws {
        let a = try groupID("a")
        let b = try groupID("b")
        var fnUp = GroupModeState(selected: a)
        fnUp.select(b)
        #expect(fnUp.acceptsSwitchPress == true)
        #expect(fnUp.selected == b)
        var fnHeld = GroupModeState(selected: a, isFnHeld: true)
        fnHeld.select(b)
        #expect(fnHeld.acceptsSwitchPress == false)
        #expect(fnHeld.selected == b)
    }
}
