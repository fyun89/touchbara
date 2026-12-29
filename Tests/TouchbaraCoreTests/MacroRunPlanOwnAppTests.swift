import Testing

@testable import TouchbaraCore

private typealias Fixture = MacroRunFixture

/// Touchbara as the target of an Open App step. A run never brings Touchbara forward, so no key or piece can be
/// typed into it. These tests drive the plan with events only, so no app is opened and no clock runs.
@Suite("Macro run plan: Touchbara as an Open App target")
struct MacroRunPlanOwnAppTests {
    /// Input: an Open App step whose app is Touchbara itself, after the run starts and the runner answers for that
    /// step with Touchbara's bundle id. Expected: stop with anotherAppInFront, and no step runs. Why: a macro never
    /// brings Touchbara forward, so a run cannot type into Touchbara.
    @Test("an Open App step whose app is Touchbara stops before the step runs")
    func openAppOfTouchbaraStopsBeforeItRuns() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        let touchbara = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.touchbaraBundle)
        #expect(
            Fixture.drive(&plan, [Fixture.started, touchbara])
                == [.resolveApp(step: 0), .stop(.anotherAppInFront)])
        #expect(plan.state == .stopped(.anotherAppInFront))
    }

    /// Input: a web address whose handler is Touchbara, after the run starts and the runner answers for that step
    /// with Touchbara's bundle id. Expected: stop with anotherAppInFront, and the address is not opened. Why: an
    /// address that Touchbara handles would bring Touchbara forward in the same way, so the run stops for it too.
    @Test("a web address whose handler is Touchbara stops before the address opens")
    func webAddressHandledByTouchbaraStopsBeforeItOpens() throws {
        var plan = try Fixture.makePlan(Fixture.webThenKey)
        let touchbara = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.touchbaraBundle)
        #expect(
            Fixture.drive(&plan, [Fixture.started, touchbara])
                == [.resolveApp(step: 0), .stop(.anotherAppInFront)])
        #expect(plan.state == .stopped(.anotherAppInFront))
    }

    /// Input: an Open App step of another app, with Touchbara's own bundle id known. Expected: the app is asked for,
    /// and then runStep 0 with its wait for that app. Why: the check refuses Touchbara alone, so every other app
    /// still opens.
    @Test("an Open App step of another app still runs while Touchbara's own bundle id is known")
    func openAppOfAnotherAppStillRuns() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        let opened = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
        #expect(
            Fixture.drive(&plan, [Fixture.started, opened])
                == [
                    .resolveApp(step: 0), .runStep(index: 0),
                    .waitForApp(bundleID: Fixture.openedBundle, seconds: 5)
                ])
    }

    /// Input: an Open App step of another app while Touchbara's own bundle id is unknown (nil). Expected: stop with
    /// anotherAppInFront, and nothing runs. Why: without Touchbara's id the step cannot be shown to open another app,
    /// so the run refuses it rather than risk opening Touchbara.
    @Test("an Open App step refuses to run while Touchbara's own bundle id is unknown")
    func openAppRefusesWhileTheOwnBundleIDIsUnknown() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey, ownBundleID: nil)
        let opened = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
        #expect(
            Fixture.drive(&plan, [Fixture.started, opened])
                == [.resolveApp(step: 0), .stop(.anotherAppInFront)])
    }
}
