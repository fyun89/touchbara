import Testing

@testable import TouchbaraCore

/// The policy the scenario runs with: five seconds, and one counted press sends a temporary view back.
private func oneClickPolicy() -> ReturnPolicy {
    ReturnPolicy(seconds: 5, clicks: .one)
}

/// The view list of the two prebuilt groups with `frontBundleID` in front, with take-over on unless `takeOver` is
/// false. With take-over on and no pin, a preset app's view is the main view. With take-over off that view only joins
/// the cycle, so a focus change to such an app changes the list and leaves the main view on function keys.
private func views(_ frontBundleID: String?, takeOver: Bool = true) -> BarViews {
    BarViews(document: BarViewsFixtures.document(takeOver: takeOver), frontBundleID: frontBundleID)
}

/// The lift of a slider that a view change let go, which the controller must not count as a press: the finger
/// is still down, so the lift only ends the drag the view change interrupted.
@Suite("The lift of a slider that a view change let go")
struct SliderLiftGuardTests {
    // Input: a press on a slider and then its lift, with no view change in between. Expected: the lift counts
    // as a press. Why: the swallow applies only after a view change let a held slider go, so an ordinary lift
    // still counts.
    @Test("an ordinary lift with no view change counts as a press")
    func anOrdinaryLiftWithNoViewChangeCountsAsAPress() {
        var lift = SliderLiftGuard()
        lift.sliderPressed()
        #expect(lift.sliderLifted() == true)
    }

    // Input: a press on a slider, then a view change that let the held slider go, then the lift. Expected: the
    // swallow is armed and the lift counts as no press. Why: the finger is still down, so the lift is the tail
    // of the drag that the view change interrupted, and counting it would send a kept temporary view back to
    // main.
    @Test("a view change that lets a held slider go swallows its lift")
    func aViewChangeThatLetsAHeldSliderGoSwallowsItsLift() {
        var lift = SliderLiftGuard()
        lift.sliderPressed()
        lift.viewChanged(sliderWasHeld: true)
        #expect(lift.swallowsNextLift == true, "the lift is to come and is swallowed")
        #expect(lift.sliderLifted() == false, "the lift counts as no press")
    }

    // Input: a view change that let a held slider go, then its lift, then a second press and lift on a slider.
    // Expected: the swallowed lift spends the swallow, and the second lift counts. Why: the swallow is spent by the
    // lift it swallowed, and the next press is a press of its own.
    @Test("the swallow is spent by its lift, so the next press and lift count")
    func theSwallowIsSpentByItsLiftSoTheNextPressAndLiftCount() {
        var lift = SliderLiftGuard()
        lift.sliderPressed()
        lift.viewChanged(sliderWasHeld: true)
        _ = lift.sliderLifted()
        #expect(lift.swallowsNextLift == false, "the swallowed lift spends the swallow")
        lift.sliderPressed()
        #expect(lift.sliderLifted() == true)
    }

    // Input: a view change while no slider is held. Expected: nothing is swallowed. Why: a finger that is not on
    // a slider has no lift to come, so a view change with no held slider arms nothing.
    @Test("a view change with no held slider swallows nothing")
    func aViewChangeWithNoHeldSliderSwallowsNothing() {
        var lift = SliderLiftGuard()
        lift.viewChanged(sliderWasHeld: false)
        #expect(lift.swallowsNextLift == false)
    }

    // Input: a view change that let a held slider go, then a later view change with no slider held, then the
    // lift. Expected: the lift is still swallowed. Why: a view change that holds no slider does not disarm a
    // swallow that is still to come, since the finger on the slider is still down.
    @Test("a later view change with no held slider keeps a pending swallow")
    func aLaterViewChangeWithNoHeldSliderKeepsAPendingSwallow() {
        var lift = SliderLiftGuard()
        lift.sliderPressed()
        lift.viewChanged(sliderWasHeld: true)
        lift.viewChanged(sliderWasHeld: false)
        #expect(lift.sliderLifted() == false)
    }

    // Input: a view change that let a held slider go, then a new press on a slider, then its lift. Expected: the
    // lift counts. Why: a new press is a press of its own, so it ends the swallow of the drag that came before it.
    @Test("a new press on a slider ends an earlier swallow")
    func aNewPressOnASliderEndsAnEarlierSwallow() {
        var lift = SliderLiftGuard()
        lift.sliderPressed()
        lift.viewChanged(sliderWasHeld: true)
        lift.sliderPressed()
        #expect(lift.swallowsNextLift == false)
        #expect(lift.sliderLifted() == true)
    }

    // Input: a run on media keys (a temporary view under main function keys) with one counted press to return and
    // take-over off, a finger on a slider at 101, a focus change to Chrome at 102 that adds its app view and keeps
    // the run (the main view stays function keys), and the lift at 103 through the guard. Expected: media keys stay
    // on the bar. Why: the swallow stops the lift from counting, and counted under one click it would send the view
    // back to main.
    @Test("a finger still down after a focus change does not send a kept view back on its lift")
    func aFingerStillDownAfterAFocusChangeDoesNotSendAKeptViewBackOnItsLift() {
        let main = BarViewsFixtures.functionKeys
        let media = BarViewsFixtures.mediaKeys
        let before = views(nil, takeOver: false)
        let after = views(BarViewsFixtures.chromeID, takeOver: false)
        #expect(before != after, "the focus change changes the list, so the controller arms the guard")
        var state = GroupModeState(selected: main)
        state.select(media)
        state.sync(main: main, in: before.ids, policy: oneClickPolicy(), now: 100)
        var lift = SliderLiftGuard()
        state.sliderPressed(now: 101)
        lift.sliderPressed()
        let heldBeforeChange = state.returnTimer.pauses.contains(.slider)
        state.viewsChanged(from: before, to: after, policy: oneClickPolicy(), now: 102)
        lift.viewChanged(sliderWasHeld: heldBeforeChange)
        if lift.sliderLifted() {
            state.sliderReleased(main: main, in: after.ids, now: 103)
        }
        #expect(state.selected == media, "the kept view stays on the bar")
        #expect(state.returnTimer.isRunning == true, "and its countdown is still on")
    }

    // Input: the same run with no focus change, a finger on a slider at 101 and its lift at 103 through the guard.
    // Expected: the view goes back to main. Why: the guard swallows only the lift of a slider that a view change
    // let go, so a lift without a focus change counts its press as before.
    @Test("a lift with no focus change counts its press and returns a one-click view")
    func aLiftWithNoFocusChangeCountsItsPressAndReturnsAOneClickView() {
        let main = BarViewsFixtures.functionKeys
        let media = BarViewsFixtures.mediaKeys
        var state = GroupModeState(selected: main)
        state.select(media)
        state.sync(main: main, in: views(nil).ids, policy: oneClickPolicy(), now: 100)
        var lift = SliderLiftGuard()
        state.sliderPressed(now: 101)
        lift.sliderPressed()
        if lift.sliderLifted() {
            state.sliderReleased(main: main, in: views(nil).ids, now: 103)
        }
        #expect(state.selected == main, "the counted lift sent the view back to main")
    }
}
