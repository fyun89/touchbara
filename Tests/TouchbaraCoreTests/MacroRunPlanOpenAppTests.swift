import Testing

@testable import TouchbaraCore

private typealias Fixture = MacroRunFixture

/// The Open App steps of a run plan: the app that an address step waits for, whether the address opens an app or
/// a web page. These tests drive the plan with events only, so no app is opened and no clock runs.
@Suite("Macro run plan: Open App steps")
struct MacroRunPlanOpenAppTests {
    /// Input: an Open App step, then a key, with a healthy runner. Expected: resolveApp 0, then runStep 0 with its
    /// wait, runStep 1, and finish. Why: the run asks for the app first, moves on once the app is in front, and the
    /// next step runs in that app.
    @Test("an Open App step ends when its app comes to the front, and the next step runs in that app")
    func openAppSucceeds() throws {
        let commands = try Fixture.play(Fixture.appThenKey)
        #expect(
            commands == [
                .resolveApp(step: 0),
                .runStep(index: 0), .waitForApp(bundleID: Fixture.openedBundle, seconds: 5),
                .runStep(index: 1),
                .finish
            ])
    }

    /// Input: the app is resolved and comes forward, and then the app the run started in is in front again.
    /// Expected: the step after the Open App step runs, and the old app then stops the run at the next check. Why:
    /// once the opened app is in front, it is the remembered process, so another process is a change, even when it
    /// is the old app.
    @Test(
        "after the Open App wait the opened app is the remembered process, so the old app now stops the run")
    func openedAppIsTheRememberedProcess() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        let appResolved = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, appResolved])
        #expect(plan.handle(Fixture.openedFront) == [.runStep(index: 1)])
        #expect(plan.handle(Fixture.sameFront) == [.stop(.anotherAppInFront)])
    }

    /// Input: the app is resolved, and while the Open App step waits, another app is in front. Expected: no command
    /// until the opened app is in front, and then runStep 1. Why: the wait ends only on its own app, so another app
    /// coming forward does not end it.
    @Test("an Open App wait ignores other apps and ends only on the opened app")
    func openAppWaitIgnoresOtherApps() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        let appResolved = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, appResolved])
        #expect(plan.handle(Fixture.otherFront) == [])
        #expect(plan.handle(Fixture.openedFront) == [.runStep(index: 1)])
    }

    /// Input: the app is resolved, and the opened app is in front, but the front process has no bundle id. Expected:
    /// no command, and the run keeps waiting. Why: the wait needs the app's bundle id to match, so an unknown front app
    /// is never taken for the one an Open App step opened.
    @Test("an Open App wait never ends on a front process with no bundle id")
    func openAppWaitNeedsABundleID() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        let appResolved = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, appResolved])
        #expect(plan.handle(.frontProcess(processID: Fixture.openedApp, bundleID: nil)) == [])
        #expect(plan.state == .waitingForApp(bundleID: Fixture.openedBundle))
    }

    /// Input: an app step that the runner reports as done without waiting for the app. Expected: no command, and the
    /// run stays on the app step. Why: an app step ends only when its app is in front, so a key never reaches the old
    /// app.
    @Test("an app step does not end on stepDone, because only its app's wait ends it")
    func appStepIgnoresStepDone() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront])
        #expect(plan.handle(.stepDone) == [])
        #expect(plan.state == .running)
    }

    /// Input: an Open App step whose app is asked for, and the front check passes again before the answer. Expected:
    /// the app is asked for once, and the repeated front check asks nothing more. Why: a second request would ask the
    /// runner for the same app twice, while the answer to the first is still to come.
    @Test("an Open App step asks the runner for its app once, however often its front check passes")
    func openAppIsAskedForOnce() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        #expect(plan.handle(Fixture.started) == [.resolveApp(step: 0)])
        #expect(plan.handle(Fixture.sameFront) == [])
        #expect(plan.state == .running)
    }

    /// Input: a web address step, then a key, with a healthy runner. Expected: resolveApp 0, then runStep 0 with the
    /// wait for the browser that handles the address, runStep 1 once the browser is in front, and finish. Why: a web
    /// address opens in a browser, and the run waits for that browser as it waits for an app, so the next key never
    /// reaches the app the run started in.
    @Test("a web address step waits for its browser, and the next key runs in the browser")
    func webStepWaitsForItsBrowser() throws {
        let commands = try Fixture.play(Fixture.webThenKey)
        #expect(
            commands == [
                .resolveApp(step: 0),
                .runStep(index: 0), .waitForApp(bundleID: Fixture.browserBundle, seconds: 5),
                .runStep(index: 1),
                .finish
            ])
    }

    /// Input: a web address step whose browser is handling it, and then the runner reports the step done. Expected:
    /// no command, and the run still waits for the browser. Why: an address step ends only when its browser is in
    /// front, so a step done for the address does not let the next key reach the old app.
    @Test("a web address step does not end on stepDone, because only its browser's wait ends it")
    func webStepIgnoresStepDone() throws {
        var plan = try Fixture.makePlan(Fixture.webThenKey)
        _ = Fixture.drive(&plan, [Fixture.started, .appResolved(step: 0, bundleID: Fixture.browserBundle)])
        #expect(plan.handle(.stepDone) == [])
        #expect(plan.state == .waitingForApp(bundleID: Fixture.browserBundle))
    }

    /// Input: a web address step whose browser does not come to the front within its wait. Expected: stop with
    /// appDidNotOpen. Why: the wait limit covers a browser as it covers an app, so a browser that never comes forward
    /// ends the run.
    @Test("a web address step whose browser does not come forward stops with appDidNotOpen")
    func webStepWaitTimesOut() throws {
        var plan = try Fixture.makePlan(Fixture.webThenKey)
        _ = Fixture.drive(&plan, [Fixture.started, .appResolved(step: 0, bundleID: Fixture.browserBundle)])
        #expect(plan.handle(.appWaitTimedOut(step: 0)) == [.stop(.appDidNotOpen)])
        #expect(plan.state == .stopped(.appDidNotOpen))
    }

    /// Input: the run starts in the browser, a web address step follows, and the browser is the front process on the
    /// first poll of its wait. Expected: the step's resolve, then its wait, and runStep 1 follows on that first poll.
    /// Why: a browser already in front is the app the step waits for, so the first poll that finds it ends the wait
    /// without a second one.
    @Test("a browser already in front is adopted on the first poll of its wait")
    func browserAlreadyInFrontIsAdoptedOnFirstPoll() throws {
        var plan = try Fixture.makePlan(Fixture.webThenKey)
        let started = MacroRunEvent.started(allowed: true, processID: Fixture.browserApp)
        let commands = Fixture.drive(&plan, [started, .appResolved(step: 0, bundleID: Fixture.browserBundle)])
        #expect(
            commands == [
                .resolveApp(step: 0), .runStep(index: 0),
                .waitForApp(bundleID: Fixture.browserBundle, seconds: 5)
            ])
        #expect(plan.handle(Fixture.browserFront) == [.runStep(index: 1)])
    }

    /// Input: an Open App step whose app the runner never resolves, and the wait runs out. Expected: stop with
    /// appDidNotOpen, and nothing is opened. Why: an app that cannot be named must not stall the run, so the timeout
    /// that the runner reports for the step ends it, even before the step has run.
    @Test("an Open App step whose app never resolves stops with appDidNotOpen when its wait runs out")
    func unresolvedAppStopsWhenItsWaitRunsOut() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        _ = Fixture.drive(&plan, [Fixture.started])
        #expect(plan.handle(.appWaitTimedOut(step: 0)) == [.stop(.appDidNotOpen)])
        #expect(plan.state == .stopped(.appDidNotOpen))
    }

    /// Input: the run starts, so the app of the Open App step is asked for, and the answer comes later. Expected: no
    /// command until the answer, and then runStep 0 and its wait together. Why: the open is issued only once its app is
    /// known and is not Touchbara, so the step never runs on a guess.
    @Test("an Open App step issues its open and its wait together, and only once its app is resolved")
    func openAppWaitsForItsAppBeforeItRuns() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        #expect(plan.handle(Fixture.started) == [.resolveApp(step: 0)])
        #expect(
            plan.handle(.appResolved(step: 0, bundleID: Fixture.openedBundle))
                == [.runStep(index: 0), .waitForApp(bundleID: Fixture.openedBundle, seconds: 5)])
    }

    /// Input: a key, then an Open App step whose app is resolved before its front check passes. Expected: no command
    /// on the answer, and then runStep 1 with its wait on the front check. Why: the step waits for both of its checks,
    /// and the app's answer counts whichever check comes first.
    @Test("an Open App step after a key waits for its app first, and then for its front check")
    func openAppAfterAKeyWaitsForItsAppFirst() throws {
        var plan = try Fixture.makePlan(Fixture.keyThenApp)
        _ = Fixture.drive(&plan, [Fixture.started, .stepDone])
        #expect(plan.handle(.appResolved(step: 1, bundleID: Fixture.openedBundle)) == [])
        #expect(
            plan.handle(Fixture.sameFront)
                == [.runStep(index: 1), .waitForApp(bundleID: Fixture.openedBundle, seconds: 5)])
    }

    /// Input: a key, then an Open App step whose front check passes before its app is resolved. Expected: the front
    /// check asks the runner for the app of step 1, and runStep 1 with its wait follows the answer. Why: the front
    /// check is one of the two checks, so it is the point where the app is asked for, and the answer then completes
    /// the step.
    @Test("an Open App step after a key asks for its app on its front check, and runs on the answer")
    func openAppAfterAKeyWaitsForItsFrontCheckFirst() throws {
        var plan = try Fixture.makePlan(Fixture.keyThenApp)
        _ = Fixture.drive(&plan, [Fixture.started, .stepDone])
        #expect(plan.handle(Fixture.sameFront) == [.resolveApp(step: 1)])
        #expect(
            plan.handle(.appResolved(step: 1, bundleID: Fixture.openedBundle))
                == [.runStep(index: 1), .waitForApp(bundleID: Fixture.openedBundle, seconds: 5)])
    }
}
