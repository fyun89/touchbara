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

@Suite("Holding fn shows the group the choice names, or the next group, as the caller passes it")
struct GroupModeStateFnHoldChoiceTests {
    // Input: groups a, b and c, the bar on a, fn held, and the chosen group c. Expected: c on screen while fn
    // is held, and a still selected. Why: a chosen group is what fn shows while the bar is on another view.
    @Test("a chosen group shows while fn is held, and the bar's own view comes back on release")
    func groupChoiceShowsTheChosenGroupWhenTheBarIsElsewhere() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let chosen: FnHoldChoice = .group(groups[2])
        var state = GroupModeState(selected: groups[0])
        state.setFnHeld(true)
        #expect(state.visible(in: groups, choice: chosen) == groups[2])
        #expect(state.selected == groups[0], "holding fn never moves the selection")
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: chosen) == groups[0], "release shows a again")
    }

    // Input: groups a, b and c, the bar on b, which is the chosen group, and fn held. Expected: b on screen
    // and still selected, and b after release. Why: the chosen group is already on screen, so holding fn
    // changes nothing.
    @Test("holding fn while the bar is on the chosen group changes nothing")
    func groupChoiceChangesNothingOnTheChosenGroup() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let chosen: FnHoldChoice = .group(groups[1])
        var state = GroupModeState(selected: groups[1], isFnHeld: true)
        #expect(state.visible(in: groups, choice: chosen) == groups[1])
        #expect(state.selected == groups[1])
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: chosen) == groups[1], "the bar stays on b")
    }

    // Input: the groups a and b with the app view last, the app view on screen, fn held, and the chosen group
    // a. Expected: a on screen while fn is held, and the app view again on release. Why: a chosen group shows
    // over the app view too, and release brings the app view back.
    @Test("a chosen group shows over the app view, and release brings the app view back")
    func groupChoiceShowsOverTheAppView() throws {
        let groups = try groupIDs(["a", "b"]) + [GroupID.appView]
        let chosen: FnHoldChoice = .group(groups[0])
        var state = GroupModeState(selected: GroupID.appView, isFnHeld: true)
        #expect(state.visible(in: groups, choice: chosen) == groups[0])
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: chosen) == GroupID.appView)
    }

    // Input: one group a, which is the chosen group, with fn held. Expected: a on screen. Why: with one group
    // fn has nothing else to show, so the chosen group shows as the one group does with fn up.
    @Test("with one group a group choice changes nothing")
    func groupChoiceWithOneGroupChangesNothing() throws {
        let groups = try groupIDs(["a"])
        let state = GroupModeState(selected: groups[0], isFnHeld: true)
        #expect(state.visible(in: groups, choice: .group(groups[0])) == groups[0])
    }

    // Input: groups a and b, the bar on a, fn held, and a chosen group that the list lacks. Expected: a on
    // screen, which is what fn up shows, with no trap. Why: a choice the list lacks must not stop the bar
    // from showing a group.
    @Test("a group choice the list lacks shows what fn up shows")
    func groupChoiceMissingFromTheListShowsWhatFnUpShows() throws {
        let groups = try groupIDs(["a", "b"])
        let chosen: FnHoldChoice = .group(try groupID("gone"))
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        #expect(state.visible(in: groups, choice: chosen) == groups[0])
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: chosen) == groups[0])
    }

    // Input: groups a, b and the app view, fn held, the next-group choice, and the bar on each view in turn.
    // Expected: the view after it on screen, with the first group after the app view. Why: the next-group
    // choice keeps today's stepping from every view, the app view included.
    @Test(
        "the next-group choice steps from each view to the next, wrapping, as it does today",
        arguments: [0, 1, 2])
    func nextGroupStepsFromEachViewWrapping(position: Int) throws {
        let groups = try groupIDs(["a", "b"]) + [GroupID.appView]
        let state = GroupModeState(selected: groups[position], isFnHeld: true)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[(position + 1) % 3], "\(position)")
        #expect(state.selected == groups[position], "holding fn never moves the selection")
    }

    // Input: one group a with fn held and the next-group choice, and then an empty list. Expected: the one
    // group on screen both times. Why: with one view, or none, fn has nothing to step to.
    @Test("with one view or none, the next-group choice changes nothing")
    func nextGroupWithOneViewOrNoneChangesNothing() throws {
        let groups = try groupIDs(["a"])
        let state = GroupModeState(selected: groups[0], isFnHeld: true)
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[0])
        #expect(
            state.visible(in: [], choice: .nextGroup) == groups[0], "with no list fn shows the selected group"
        )
    }

    // Input: groups a, b and c, the chosen group c, fn held, the bar on a, and show b. Expected: b selected,
    // and c on screen while fn is held. Why: under a group choice the shown group is selected, and fn still
    // shows the chosen group.
    @Test("showing under a group choice selects the shown group, and fn still shows the chosen group")
    func showUnderAGroupChoiceSelectsTheShownGroup() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let chosen: FnHoldChoice = .group(groups[2])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.show(groups[1], in: groups, choice: chosen)
        #expect(state.selected == groups[1])
        #expect(state.visible(in: groups, choice: chosen) == groups[2])
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: chosen) == groups[1], "release returns to the shown group")
    }

    // Input: groups a and b, fn held, the next-group choice, and show b. Expected: a selected, and b on
    // screen while fn is held. Why: with the next-group choice fn steps to the shown group, so the selection
    // is the group before it.
    @Test("showing under the next-group choice keeps the step back, so fn shows the shown group")
    func showUnderNextGroupKeepsTheStepBack() throws {
        let groups = try groupIDs(["a", "b"])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.show(groups[1], in: groups, choice: .nextGroup)
        #expect(state.selected == groups[0])
        #expect(state.visible(in: groups, choice: .nextGroup) == groups[1])
    }

    // Input: groups a, b and c with fn up, show c, with each choice in turn. Expected: c selected and on
    // screen both times. Why: with fn up the choice does not matter, and showing a group selects it.
    @Test("with fn up, showing selects the group whatever the choice")
    func showWithFnUpSelectsTheGroupWhateverTheChoice() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let choices: [FnHoldChoice] = [.group(groups[0]), .nextGroup]
        for choice in choices {
            var state = GroupModeState(selected: groups[0])
            state.show(groups[2], in: groups, choice: choice)
            #expect(state.selected == groups[2])
            #expect(state.visible(in: groups, choice: choice) == groups[2])
            #expect(state.isFnHeld == false)
        }
    }

    // Input: one group a, fn held, show a, with each choice in turn. Expected: a selected and on screen. Why:
    // with one group there is nothing for fn to step to, so showing the group selects it whatever the choice.
    @Test("with one group, showing selects it whatever the choice")
    func showWithOneGroupSelectsItWhateverTheChoice() throws {
        let groups = try groupIDs(["a"])
        let choices: [FnHoldChoice] = [.group(groups[0]), .nextGroup]
        for choice in choices {
            var state = GroupModeState(selected: groups[0], isFnHeld: true)
            state.show(groups[0], in: groups, choice: choice)
            #expect(state.selected == groups[0])
            #expect(state.visible(in: groups, choice: choice) == groups[0])
        }
    }

    // Input: groups a, b and c, the chosen group b, fn held, and show `gone`, which the list lacks. Expected:
    // the state is unchanged and b stays on screen. Why: an id the list lacks is ignored whatever fn does and
    // whatever the choice.
    @Test("showing a group the list lacks changes nothing under a group choice")
    func showUnknownGroupUnderAGroupChoiceChangesNothing() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let gone = try groupID("gone")
        let chosen: FnHoldChoice = .group(groups[1])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        let before = state
        state.show(gone, in: groups, choice: chosen)
        #expect(state == before)
        #expect(state.visible(in: groups, choice: chosen) == groups[1])
    }

    // Input: groups a, b and c with a the main view, the bar on b on a five second timer, fn held under the
    // group choice c. Expected: the return waits while fn is held, and when fn is let go the whole five
    // seconds start again. Why: fn holds the return of a temporary view today, and a group choice does not
    // change that.
    @Test("holding fn under a group choice holds the return of a temporary view, as it does today")
    func groupChoiceHoldsTheReturnWhileFnIsHeld() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let chosen: FnHoldChoice = .group(groups[2])
        let policy = ReturnPolicy(seconds: 5, clicks: .timer)
        var state = GroupModeState(selected: groups[1])
        state.sync(main: groups[0], in: groups, policy: policy, now: 0)
        state.setFnHeld(true, now: 1)
        #expect(state.tick(main: groups[0], in: groups, now: 1000) == .stay, "fn holds the return")
        #expect(state.visible(in: groups, choice: chosen) == groups[2])
        state.setFnHeld(false, now: 1000)
        #expect(state.tick(main: groups[0], in: groups, now: 1004.9) == .stay, "the wait starts again")
        #expect(state.tick(main: groups[0], in: groups, now: 1005) == .returnToMain)
    }

    // Input: groups a, b and c, the bar on a, fn held, the chosen group b, and a pin of b, which is on screen
    // while fn is held. Expected: b on screen after fn is let go, and no temporary view. Why: a pin makes the
    // pinned group the main view, so release must leave the bar on it and not return to a.
    @Test("a pin under a group choice stays on the pinned group after fn is let go")
    func pinUnderAGroupChoiceStaysOnThePinnedGroupAfterRelease() throws {
        let groups = try groupIDs(["a", "b", "c"])
        let chosen: FnHoldChoice = .group(groups[1])
        var state = GroupModeState(selected: groups[0], isFnHeld: true)
        state.show(groups[1], in: groups, choice: chosen)
        #expect(state.visible(in: groups, choice: chosen) == groups[1])
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: chosen) == groups[1], "release stays on the pinned group")
        #expect(!state.isTemporary(main: groups[1], in: groups), "the pinned group is the main view")
    }

    // Input: groups a, b and the app view, the bar on the app view, fn held, the chosen group a, and a pin
    // of a, which is on screen while fn is held. Expected: a on screen after fn is let go. Why: a pin over
    // the app view under a group choice leaves the pinned group for release, as a pin from elsewhere does.
    @Test("a pin over the app view under a group choice stays on the pinned group after fn is let go")
    func pinOverTheAppViewUnderAGroupChoiceStaysOnThePinnedGroup() throws {
        let groups = try groupIDs(["a", "b"]) + [GroupID.appView]
        let chosen: FnHoldChoice = .group(groups[0])
        var state = GroupModeState(selected: GroupID.appView, isFnHeld: true)
        state.show(groups[0], in: groups, choice: chosen)
        state.setFnHeld(false)
        #expect(state.visible(in: groups, choice: chosen) == groups[0], "release stays on the pinned group")
    }
}
