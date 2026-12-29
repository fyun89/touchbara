import Testing

@testable import TouchbaraCore

private typealias Fixture = MacroRunFixture

/// The progress of a run plan: the share of the run that is done. A Type Text run counts typed pieces over
/// pieces, and a Run Steps run counts finished steps over steps. These tests drive the plan with events only.
@Suite("Macro run plan: progress")
struct MacroRunPlanProgressTests {

    /// Input: a text of three pieces, typed one piece at a time, with the checks passing. Expected: the
    /// progress is 0, then one third, two thirds and 1 as the pieces are typed. Why: a Type Text run shows
    /// typed pieces over pieces.
    @Test("the progress of a Type Text run is the typed pieces over the pieces")
    func typeTextProgress() throws {
        var plan = try Fixture.makePlan(Fixture.typedLong)
        _ = plan.handle(Fixture.started)
        #expect(plan.progress == 0)
        _ = Fixture.drive(&plan, [Fixture.sameFront, Fixture.secureClear, .pieceTyped])
        #expect(plan.progress == 1.0 / 3.0)
        _ = Fixture.drive(
            &plan, [Fixture.sameFront, .paceElapsed, Fixture.sameFront, Fixture.secureClear, .pieceTyped])
        #expect(plan.progress == 2.0 / 3.0)
        _ = Fixture.drive(
            &plan, [Fixture.sameFront, .paceElapsed, Fixture.sameFront, Fixture.secureClear, .pieceTyped])
        #expect(plan.progress == 1)
    }

    /// Input: a key, a Wait step, and a key, each finished in turn. Expected: the progress is 0, then one
    /// third, two thirds and 1. Why: a Run Steps run shows finished steps over steps.
    @Test("the progress of a Run Steps run is the finished steps over the steps")
    func runStepsProgress() throws {
        var plan = try Fixture.makePlan(.steps([Fixture.keyStep, .wait(milliseconds: 300), Fixture.keyStep]))
        _ = plan.handle(Fixture.started)
        #expect(plan.progress == 0)
        _ = Fixture.drive(&plan, [Fixture.sameFront, .stepDone])
        #expect(plan.progress == 1.0 / 3.0)
        _ = Fixture.drive(&plan, [Fixture.sameFront, .paceElapsed])
        #expect(plan.progress == 2.0 / 3.0)
        _ = Fixture.drive(&plan, [Fixture.sameFront, .stepDone])
        #expect(plan.progress == 1)
    }

    /// Input: two keys, the first one done, then a second press. Expected: the stopped run keeps the half it
    /// had done. Why: a stopped run shows how far it got, so it does not jump to full or back to empty.
    @Test("a stopped run keeps the progress it had")
    func stoppedRunKeepsProgress() throws {
        var plan = try Fixture.makePlan(.steps([Fixture.keyStep, Fixture.keyStep]))
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, .stepDone])
        _ = plan.handle(.pressedAgain)
        #expect(plan.progress == 0.5)
    }

    /// Input: Type Text with Press Return set, with its one piece typed and the Return key not yet pressed.
    /// Expected: the progress is 1 and the run is still running. Why: the progress counts pieces, so the
    /// Return key after the text does not move it.
    @Test("pieces over pieces: a Press Return key after the text does not count as a piece")
    func returnDoesNotCountAsAPiece() throws {
        var plan = try Fixture.makePlan(.typeText(Fixture.shortText, pressReturn: true))
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, Fixture.secureClear, .pieceTyped])
        #expect(plan.progress == 1)
        #expect(plan.state == .running)
    }
}
