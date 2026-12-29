import Testing

@testable import TouchbaraCore

private typealias Fixture = MacroRunFixture

/// Two Open App steps in a row, then a key. Each address step waits for its own app, so a late report that belongs
/// to an earlier step must not change the step in hand. These tests drive the plan with events only.
@Suite("Macro run plan: steps in order")
struct MacroRunPlanStepTests {
    /// Open the app, open the web address, then press the key.
    private static let twoOpens = BarAction.steps([
        .openURL(Fixture.appURL), .openURL(Fixture.webURL), Fixture.keyStep
    ])

    /// Input: the first app comes to the front, so the second step asks for its app, and then the first step's wait
    /// timer fires late. Expected: no stop, the run is still running, and the second step's app still runs its step
    /// once it is resolved. Why: a timer for a step that has already run is not the wait the run is in, so it must
    /// not stop the run.
    @Test("a late timeout of an earlier Open step does not stop the next step while its app is resolved")
    func lateTimeoutBeforeTheNextAppIsResolved() throws {
        var plan = try Fixture.makePlan(Self.twoOpens)
        _ = Fixture.drive(
            &plan,
            [
                Fixture.started, Fixture.sameFront, .appResolved(step: 0, bundleID: Fixture.openedBundle),
                Fixture.openedFront
            ])
        #expect(plan.handle(.appWaitTimedOut(step: 0)) == [])
        #expect(plan.state == .running)
        #expect(
            plan.handle(.appResolved(step: 1, bundleID: Fixture.browserBundle))
                == [.runStep(index: 1), .waitForApp(bundleID: Fixture.browserBundle, seconds: 5)])
    }

    /// Input: the second step's app is in its wait, and the first step's wait timer fires late. Expected: no stop,
    /// and the run still waits for the second step's app, which then comes to the front and ends that step. Why: the
    /// wait that is running belongs to the second step, so the first step's late timer must not end it early.
    @Test("a late timeout of an earlier Open step does not end the wait of the next one")
    func lateTimeoutDuringTheNextWait() throws {
        var plan = try Fixture.makePlan(Self.twoOpens)
        _ = Fixture.drive(
            &plan,
            [
                Fixture.started, Fixture.sameFront, .appResolved(step: 0, bundleID: Fixture.openedBundle),
                Fixture.openedFront, .appResolved(step: 1, bundleID: Fixture.browserBundle)
            ])
        #expect(plan.handle(.appWaitTimedOut(step: 0)) == [])
        #expect(plan.state == .waitingForApp(bundleID: Fixture.browserBundle))
        #expect(plan.handle(Fixture.browserFront) == [.runStep(index: 2)])
    }

    /// Input: the first app comes to the front, and then an answer for the first step, which the runner gave before
    /// that step ran, arrives. Expected: no command, and the run is still running. Why: the answer names the first
    /// app, which the second step never opens, so it must not be taken as the second step's app. The answer for the
    /// second step still counts.
    @Test("an answer for an earlier Open step is not taken for the app of the next one")
    func staleResolveForAnEarlierStep() throws {
        var plan = try Fixture.makePlan(Self.twoOpens)
        _ = Fixture.drive(
            &plan,
            [
                Fixture.started, Fixture.sameFront, .appResolved(step: 0, bundleID: Fixture.openedBundle),
                Fixture.openedFront
            ])
        #expect(plan.handle(.appResolved(step: 0, bundleID: Fixture.openedBundle)) == [])
        #expect(plan.state == .running)
        #expect(
            plan.handle(.appResolved(step: 1, bundleID: Fixture.browserBundle))
                == [.runStep(index: 1), .waitForApp(bundleID: Fixture.browserBundle, seconds: 5)])
    }
}
