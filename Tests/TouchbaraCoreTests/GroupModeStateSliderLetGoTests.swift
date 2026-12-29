import Foundation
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

/// The policy a state runs with: `seconds` to wait, and `clicks` for what a counted press does.
private func policy(_ seconds: Int = 5, _ clicks: ReturnClicks = .one) -> ReturnPolicy {
    ReturnPolicy(seconds: seconds, clicks: clicks)
}

/// The set of pauses `reasons`, written as a literal so a test can compare the pauses of a timer with one.
private func pauses(_ reasons: ReturnPause...) -> Set<ReturnPause> {
    Set(reasons)
}

/// A finger left a slider while fn is held or the Edit Bar is open, which is the release the app dropped
/// before. Only the slider pause ends: the release counts as no press, so nothing is counted and the view
/// never returns by it.
@Suite("A slider let go while fn or the editor holds the bar")
struct GroupModeStateSliderLetGoTests {
    // Input: a run on `b` started at 100, a finger on a slider at 101, fn held at 102 and the finger leaving
    // the slider at 103. Expected: the `.slider` pause is gone with the `.fn` pause kept, `b` is still
    // selected and the timer still runs. Why: the let go ends the pause of the slider alone, and the view
    // stays while another pause still holds the bar.
    @Test("a slider that fn holds lets go of its own pause alone")
    func aSliderThatFnHoldsLetsGoOfItsOwnPauseAlone() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.sliderPressed(now: 101)
        state.setFnHeld(true, now: 102)
        state.sliderLetGo(now: 103)
        #expect(state.returnTimer.pauses == pauses(.fn), "only the slider pause ends")
        #expect(state.selected == groups[1], "the view never returns by the let go")
        #expect(state.returnTimer.isRunning == true, "and the countdown is still on")
    }

    // Input: the same run under a policy of five seconds and one click, a slider that fn holds, and a `tick`
    // at 1000, well past the deadline the run had before the slider. Expected: `.stay` and `b` still
    // selected. Why: the release of a held slider counts as no press, so it counts nothing, and the pause
    // that is left holds the countdown, so no tick can return the view either.
    @Test("the let go of a slider that fn holds counts nothing and returns nothing")
    func theLetGoOfASliderThatFnHoldsCountsNothingAndReturnsNothing() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(5, .one), now: 100)
        state.sliderPressed(now: 101)
        state.setFnHeld(true, now: 102)
        state.sliderLetGo(now: 103)
        let outcome = state.tick(main: groups[0], in: groups, now: 1000)
        #expect(outcome == .stay)
        #expect(state.selected == groups[1])
    }

    // Input: the run of the first test, with fn let go at 200 after the slider let go at 103. Expected: no
    // pause left, and the countdown whole from 200, so it runs out at 205 and not at 204.9. Why: the last
    // pause of the bar ending starts the countdown again in full, and the let go of the slider has to leave
    // that moment ready for the last pause, which is fn here.
    @Test("the countdown starts again in full once fn lets go after the slider")
    func theCountdownStartsAgainInFullOnceFnLetsGoAfterTheSlider() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.sliderPressed(now: 101)
        state.setFnHeld(true, now: 102)
        state.sliderLetGo(now: 103)
        state.setFnHeld(false, now: 200)
        #expect(state.returnTimer.pauses.isEmpty)
        #expect(state.returnTimer.isRunning == true)
        #expect(state.returnTimer.hasExpired(at: 204.9) == false, "a whole wait from the last let go")
        #expect(state.returnTimer.hasExpired(at: 205) == true, "and it is the whole wait of the policy")
    }

    // Input: a run on `b` started at 100, a finger on a slider at 101, the Edit Bar opened at 102 and the
    // finger leaving the slider at 103. Expected: the `.slider` pause is gone with the `.editing` pause
    // kept, `b` is still selected and the timer still runs. Why: working in the Edit Bar holds the bar the
    // same way fn does, so the let go of the slider ends only its own pause.
    @Test("a slider the editor holds lets go of its own pause alone")
    func aSliderTheEditorHoldsLetsGoOfItsOwnPauseAlone() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        state.sliderPressed(now: 101)
        state.setEditing(true, now: 102)
        state.sliderLetGo(now: 103)
        #expect(state.returnTimer.pauses == pauses(.editing), "only the slider pause ends")
        #expect(state.selected == groups[1], "the view never returns by the let go")
        #expect(state.returnTimer.isRunning == true, "and the countdown is still on")
    }

    // Input: a run on `b` started at 100 with no pause at all, and a slider let go at 150. Expected: the
    // state exactly as it was, no pause, and the deadline still the one of 105. Why: a let go with no slider
    // pause has no pause to clear, so it must not touch the countdown either.
    @Test("a slider let go with no slider pause changes nothing at all")
    func aSliderLetGoWithNoSliderPauseChangesNothingAtAll() throws {
        let groups = try groupIDs(["a", "b", "c"])
        var state = GroupModeState(selected: groups[0])
        state.select(groups[1])
        state.sync(main: groups[0], in: groups, policy: policy(), now: 100)
        let before = state
        state.sliderLetGo(now: 150)
        #expect(state == before, "nothing of the state changes")
        #expect(state.returnTimer.pauses.isEmpty)
        #expect(state.returnTimer.hasExpired(at: 104.9) == false, "the deadline is still the one of 105")
        #expect(state.returnTimer.hasExpired(at: 105) == true)
    }
}
