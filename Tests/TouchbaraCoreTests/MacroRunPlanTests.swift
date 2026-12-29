import Testing

@testable import TouchbaraCore

private typealias Fixture = MacroRunFixture

/// The run plan of a macro button: a pure state machine that takes the events a runner reports and answers
/// with the commands the runner carries out next. These tests drive it with events only, so no key is posted
/// and no clock runs.
@Suite("Macro run plan")
struct MacroRunPlanTests {
    // MARK: Building a plan

    /// Input: a Type Text action of "ab". Expected: one typed-text step, and the pieces are the cut of the
    /// text. Why: the runner maps each command's index to these lists, so both must be the ones the rule
    /// made.
    @Test("a Type Text action is one typed-text step, and its pieces are the cut of its text")
    func typeTextIsOneStep() throws {
        let plan = try Fixture.makePlan(Fixture.typed)
        #expect(plan.steps == [.typeText(Fixture.shortText)])
        #expect(plan.pieces == TypedPieces.cut(Fixture.shortText))
    }

    /// Input: a Type Text action with Press Return set. Expected: the text step, then a Return key step (key
    /// code 36). Why: the Return after the text runs as a step, so it goes through the same front check as
    /// every key.
    @Test("Press Return after typing adds a Return key step after the text")
    func pressReturnAddsAReturnStep() throws {
        let plan = try Fixture.makePlan(.typeText(Fixture.shortText, pressReturn: true))
        #expect(plan.steps == [.typeText(Fixture.shortText), .keystroke(keyCode: 36, modifiers: [])])
    }

    /// Input: a Run Steps action of a keystroke and a wait. Expected: the same steps in the same order, and
    /// no added step. Why: only Press Return after typing adds a step, so a Run Steps action runs exactly
    /// what the user built.
    @Test("a Run Steps action keeps its steps in order and adds none")
    func runStepsKeepsItsSteps() throws {
        let steps: [MacroStep] = [Fixture.keyStep, .wait(milliseconds: 300)]
        let plan = try Fixture.makePlan(.steps(steps))
        #expect(plan.steps == steps)
    }

    /// Input: a Run Steps action of a text of three pieces, a key, and a text of one piece. Expected: the
    /// four pieces in run order. Why: typePiece counts across the whole run, so the runner needs the pieces
    /// in the order they are typed.
    @Test("the pieces of a run are the pieces of its typed steps, in run order")
    func piecesFollowTheRunOrder() throws {
        let steps: [MacroStep] = [.typeText(Fixture.longText), Fixture.keyStep, .typeText(Fixture.shortText)]
        let plan = try Fixture.makePlan(.steps(steps))
        #expect(plan.pieces == TypedPieces.cut(Fixture.longText) + TypedPieces.cut(Fixture.shortText))
        #expect(plan.pieces.count == 4)
    }

    /// Input: a keystroke action, which is not a macro. Expected: no plan. Why: only Type Text and Run Steps
    /// run through a plan, so any other action has nothing to run.
    @Test("an action that is not a macro has no run plan")
    func aNonMacroHasNoPlan() {
        #expect(MacroRunPlan(action: .keystroke(keyCode: 1, modifiers: []), ownBundleID: nil) == nil)
    }

    /// Input: a Type Text action with an empty text. Expected: no plan. Why: the text rule refuses an empty
    /// text, and the plan asks that rule, so an empty text never reaches the runner.
    @Test("a Type Text action with an empty text has no run plan")
    func anEmptyTextHasNoPlan() {
        #expect(MacroRunPlan(action: .typeText("", pressReturn: false), ownBundleID: nil) == nil)
    }

    /// Input: a Type Text action one character over the typed-text limit. Expected: no plan. Why: the limit
    /// is the text rule's, so a text that the file reader refuses is refused by the plan too.
    @Test("a Type Text action over the typed-text limit has no run plan")
    func anOverLongTextHasNoPlan() {
        let text = String(repeating: "a", count: BarAction.typeTextLimit + 1)
        #expect(MacroRunPlan(action: .typeText(text, pressReturn: false), ownBundleID: nil) == nil)
    }

    /// Input: a Type Text action with a line break in it. Expected: no plan. Why: a line break is never
    /// typed, and the text rule refuses it, so the plan refuses it too.
    @Test("a Type Text action with a line break has no run plan")
    func aLineBreakHasNoPlan() {
        #expect(MacroRunPlan(action: .typeText("a\nb", pressReturn: false), ownBundleID: nil) == nil)
    }

    /// Input: a Run Steps action with no steps, and one with one more step than a run holds. Expected: no
    /// plan for either. Why: the step count is the steps rule's, and a run that the rule refuses is never
    /// started.
    @Test("a Run Steps action with no steps, or too many, has no run plan")
    func aStepCountOutOfRangeHasNoPlan() {
        #expect(MacroRunPlan(action: .steps([]), ownBundleID: nil) == nil)
        let tooMany = [MacroStep](repeating: Fixture.keyStep, count: MacroRule.stepCountRange.upperBound + 1)
        #expect(MacroRunPlan(action: .steps(tooMany), ownBundleID: nil) == nil)
    }

    /// Input: a Type Text action built without a pacing value, and one built with a value. Expected: the
    /// first has the named default, and the second keeps its value. Why: the pause between pieces comes from
    /// one named default, which the measurement sets, and a caller's value is never overridden.
    @Test("the pacing is the named default unless the caller gives one")
    func pacingIsTheNamedDefault() throws {
        let byDefault = try #require(MacroRunPlan(action: Fixture.typed, ownBundleID: nil))
        #expect(byDefault.pacingMilliseconds == MacroRunPlan.defaultPacingMilliseconds)
        #expect(try Fixture.makePlan(Fixture.typed).pacingMilliseconds == Fixture.pacing)
    }

    // MARK: Starting

    /// Input: the start check refuses. Expected: one stop command with refusedAtStart, the run is stopped,
    /// and a later check changes nothing. Why: a run whose start check fails must not type or press anything.
    @Test("a start check that refuses stops the run at once with refusedAtStart")
    func refusedStartStops() throws {
        var plan = try Fixture.makePlan(Fixture.keys)
        #expect(plan.handle(Fixture.refusedStart) == [.stop(.refusedAtStart)])
        #expect(plan.state == .stopped(.refusedAtStart))
        #expect(plan.handle(Fixture.sameFront) == [])
    }

    /// Input: a passing start check, then a second start check. Expected: the first start issues the first
    /// command, and the second answers nothing. Why: a run starts once, so a repeated start never issues a
    /// second first command.
    @Test("a started run issues its first command, and a second start changes nothing")
    func startIssuesTheFirstCommand() throws {
        var plan = try Fixture.makePlan(Fixture.keys)
        #expect(plan.handle(Fixture.started) == [.runStep(index: 0)])
        #expect(plan.state == .running)
        #expect(plan.handle(Fixture.started) == [])
    }

    // MARK: Commands

    /// Input: two keystroke steps, each checked and done in turn. Expected: runStep 0, runStep 1, then
    /// finish. Why: a keystroke step is issued as runStep with its index, and the run ends after its last
    /// step.
    @Test("a keystroke step is issued as runStep with its index, and the run finishes after the last")
    func keystrokeStepsRunInOrder() throws {
        var plan = try Fixture.makePlan(.steps([Fixture.keyStep, Fixture.keyStep]))
        let commands = Fixture.drive(
            &plan, [Fixture.started, Fixture.sameFront, .stepDone, Fixture.sameFront, .stepDone])
        #expect(commands == [.runStep(index: 0), .runStep(index: 1), .finish])
        #expect(plan.state == .finished)
    }

    /// Input: a Run Steps run of a text of three pieces, a key, and a text of one piece, with a healthy
    /// runner. Expected: typePiece 0, pace, typePiece 1, pace, typePiece 2, runStep 1, typePiece 3, then
    /// finish. Why: typePiece counts across the whole run, a pause sits only between two pieces, and a key
    /// between two texts gets no pause.
    @Test(
        "each typed piece is issued as typePiece with its index across the run, with a pause between pieces")
    func typedPiecesCountAcrossTheRun() throws {
        let steps: [MacroStep] = [.typeText(Fixture.longText), Fixture.keyStep, .typeText(Fixture.shortText)]
        let commands = try Fixture.play(.steps(steps))
        #expect(
            commands == [
                .typePiece(index: 0), .pace(milliseconds: Fixture.pacing), .typePiece(index: 1),
                .pace(milliseconds: Fixture.pacing), .typePiece(index: 2), .runStep(index: 1),
                .typePiece(index: 3), .finish
            ])
    }

    /// Input: Type Text of "ab" with Press Return set, with a healthy runner. Expected: typePiece 0, runStep
    /// 1 (the Return key), then finish. Why: the Return after the text is the last command, and it comes only
    /// after the text.
    @Test("Press Return after the text is issued after the last piece, as a key step")
    func pressReturnFollowsTheText() throws {
        let commands = try Fixture.play(.typeText(Fixture.shortText, pressReturn: true))
        #expect(commands == [.typePiece(index: 0), .runStep(index: 1), .finish])
    }

    /// Input: a Wait step of 300 milliseconds, then a key, with a healthy runner. Expected: pace 300, runStep
    /// 1, then finish. Why: a Wait step is issued as a pause of its own length, and it ends when that pause
    /// has passed.
    @Test("a Wait step is issued as a pause of its own length, and ends when the pause has passed")
    func waitStepIsAPause() throws {
        let commands = try Fixture.play(.steps([.wait(milliseconds: 300), Fixture.keyStep]))
        #expect(commands == [.pace(milliseconds: 300), .runStep(index: 1), .finish])
    }

    /// Input: two keystroke steps, the first one started and then done, and no front check yet for the
    /// second. Expected: runStep 0, then no command on the completion, then runStep 1 once the front check
    /// passes. Why: the next step waits for its own front check, so a key is never issued on a check from
    /// before it.
    @Test("the next step waits for its own front check after a step is done")
    func nextStepWaitsForItsFrontCheck() throws {
        var plan = try Fixture.makePlan(.steps([Fixture.keyStep, Fixture.keyStep]))
        #expect(Fixture.drive(&plan, [Fixture.started]) == [.runStep(index: 0)])
        #expect(Fixture.drive(&plan, [.stepDone]) == [])
        #expect(plan.state == .running)
        #expect(Fixture.drive(&plan, [Fixture.sameFront]) == [.runStep(index: 1)])
    }

    /// Input: two keystroke steps, the first one done, and then another app in front before the second.
    /// Expected: stop with anotherAppInFront, and runStep 1 is never issued. Why: the check that a key needs
    /// comes before the key, so an app change between two keys stops the run before the second key lands in
    /// the other app.
    @Test("another app in front between two keys stops the run before the second key is issued")
    func anotherAppBetweenKeysStops() throws {
        var plan = try Fixture.makePlan(.steps([Fixture.keyStep, Fixture.keyStep]))
        _ = Fixture.drive(&plan, [Fixture.started, .stepDone])
        #expect(Fixture.drive(&plan, [Fixture.otherFront]) == [.stop(.anotherAppInFront)])
        #expect(plan.state == .stopped(.anotherAppInFront))
    }

    /// Input: a Type Text action of "ab", with the start check passing and then the secure check. Expected:
    /// no command until the secure check passes, and then typePiece 0. Why: a typed piece is never issued
    /// before the secure check that comes before it, so no text is typed while a password field has focus.
    @Test("a typed piece is not issued until its secure check passes")
    func aPieceWaitsForItsSecureCheck() throws {
        var plan = try Fixture.makePlan(Fixture.typed)
        #expect(Fixture.drive(&plan, [Fixture.started]) == [])
        #expect(plan.state == .running)
        #expect(Fixture.drive(&plan, [Fixture.secureClear]) == [.typePiece(index: 0)])
    }

    /// Input: a text of three pieces, the first typed, and then the pause after it with no front check yet.
    /// Expected: no command on the completion of the piece, and pace once the front check passes. Why: a
    /// pause is a unit of its own, so it is issued only after the front check before it has passed.
    @Test("a pause after a piece is not issued until the front is checked")
    func aPauseWaitsForItsFrontCheck() throws {
        var plan = try Fixture.makePlan(Fixture.typedLong)
        #expect(Fixture.drive(&plan, [Fixture.started, Fixture.secureClear]) == [.typePiece(index: 0)])
        #expect(Fixture.drive(&plan, [.pieceTyped]) == [])
        #expect(Fixture.drive(&plan, [Fixture.sameFront]) == [.pace(milliseconds: Fixture.pacing)])
    }

    // MARK: Stop reasons

    /// Input: a key step, and another app in front before the key. Expected: stop with anotherAppInFront, and
    /// no key is issued after it. Why: a step runs only in the app that started the run.
    @Test("a front change before a step stops the run with anotherAppInFront")
    func frontChangeBeforeAStepStops() throws {
        var plan = try Fixture.makePlan(Fixture.keys)
        let commands = Fixture.drive(&plan, [Fixture.started, Fixture.otherFront])
        #expect(commands == [.runStep(index: 0), .stop(.anotherAppInFront)])
        #expect(plan.state == .stopped(.anotherAppInFront))
    }

    /// Input: Touchbara itself in front, which is a process of its own. Expected: stop with
    /// anotherAppInFront. Why: the front check compares process ids, so Touchbara in front is refused like
    /// any other app.
    @Test("Touchbara in front is another process, so it stops the run")
    func touchbaraInFrontStops() throws {
        var plan = try Fixture.makePlan(Fixture.keys)
        _ = plan.handle(Fixture.started)
        let touchbar = MacroRunEvent.frontProcess(
            processID: Fixture.touchbaraApp, bundleID: "com.touchbara.app")
        #expect(plan.handle(touchbar) == [.stop(.anotherAppInFront)])
    }

    /// Input: a text of three pieces. The first piece is typed, and then another app is in front before the
    /// pause after it is issued. Expected: the stop takes the place of the pause, and typePiece 1 is never
    /// issued. Why: the check before each unit comes before the pause and the next piece, so a front change
    /// mid-text stops the run before the rest of the text can land in the other app.
    @Test("a front change mid-text stops the run before the pause and the next piece")
    func frontChangeMidTextStopsBeforeTheNextPiece() throws {
        var plan = try Fixture.makePlan(Fixture.typedLong)
        let commands = Fixture.drive(
            &plan, [Fixture.started, Fixture.sameFront, Fixture.secureClear, .pieceTyped, Fixture.otherFront])
        #expect(commands == [.typePiece(index: 0), .stop(.anotherAppInFront)])
        #expect(!commands.contains(.typePiece(index: 1)))
        #expect(plan.state == .stopped(.anotherAppInFront))
    }

    /// Input: a password field, reported by a refused secure check before a piece. Expected: stop with
    /// secureInputOrPasswordField, no typePiece is ever issued, and a late completion of the piece is
    /// ignored. Why: nothing is typed into a password field, because a piece is issued only after its secure
    /// check passes.
    @Test("a password field before a piece stops the run, and the refused piece is never typed")
    func passwordFieldBeforeAPieceStops() throws {
        var plan = try Fixture.makePlan(Fixture.typed)
        let commands = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, Fixture.secureRefused])
        #expect(commands == [.stop(.secureInputOrPasswordField)])
        #expect(plan.handle(.pieceTyped) == [])
        #expect(plan.state == .stopped(.secureInputOrPasswordField))
    }

    /// Input: a second press while a text is typing, between two pieces. Expected: stop with pressedAgain.
    /// Why: the same button pressed again stops the run, so the user can stop the typing.
    @Test("a second press stops a macro while it types")
    func secondPressStopsTyping() throws {
        var plan = try Fixture.makePlan(Fixture.typedLong)
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, Fixture.secureClear, .pieceTyped])
        #expect(plan.handle(.pressedAgain) == [.stop(.pressedAgain)])
        #expect(plan.state == .stopped(.pressedAgain))
    }

    /// Input: a second press while an Open App step waits for its app. Expected: stop with pressedAgain. Why:
    /// the second press stops the wait too, so a slow app never holds the run.
    @Test("a second press stops a run that waits for its app")
    func secondPressStopsTheAppWait() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        let appResolved = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
        _ = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, appResolved])
        #expect(plan.handle(.pressedAgain) == [.stop(.pressedAgain)])
    }

    /// Input: an Open App step whose app is not in front for the whole wait. Expected: waitForApp with the
    /// app's bundle and 5 seconds, then stop with appDidNotOpen when the wait times out. Why: an app that
    /// does not come forward within 5 seconds stops the rest of the run, and the app is left to launch on its
    /// own.
    @Test("an Open App step that is not in front within 5 seconds stops with appDidNotOpen")
    func appWaitTimesOut() throws {
        var plan = try Fixture.makePlan(Fixture.appThenKey)
        let appResolved = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
        let commands = Fixture.drive(&plan, [Fixture.started, Fixture.sameFront, appResolved])
        #expect(
            commands == [
                .resolveApp(step: 0), .runStep(index: 0),
                .waitForApp(bundleID: Fixture.openedBundle, seconds: 5)
            ])
        #expect(plan.handle(.appWaitTimedOut(step: 0)) == [.stop(.appDidNotOpen)])
        #expect(plan.state == .stopped(.appDidNotOpen))
    }

}
