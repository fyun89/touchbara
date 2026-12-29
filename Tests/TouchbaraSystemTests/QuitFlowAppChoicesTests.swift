import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

// The apps list in the quit rule. A quit with changes held in the apps list asks about them after the bar and the
// appearance, saves them after the appearance and before the bar, and stops when the user keeps editing or when the
// save is refused. The fakes here are their own, since the fakes of the other quit tests are private to their file.
// Each test names its input, the expected output and why.

/// The order a quit does things in when the apps list has changes held.
@Suite("A quit asks about the apps list's held changes after the bar and the appearance")
struct QuitFlowAppChoicesTests {
    /// Input: a dirty bar, a dirty appearance and a dirty apps list, every answer `proceed`, every save finished.
    /// Expected: `.terminate`, and the log reads the bar's settle and read, the bar's question, the appearance's
    /// question, the apps list's question, `appearance.apply`, `appChoices.save` and then `bar.save`. Why: the apps
    /// list is asked last so the questions keep their order, and its save comes after the appearance's and before the
    /// bar's, so the bar's write, the last one, holds every change.
    @Test("the apps list is asked after the appearance, and saved between the appearance and the bar")
    func appChoicesAskedAfterAppearanceAndSavedBeforeBar() {
        let log = AppChoicesQuitLog()
        let bar = AppChoicesQuitBar(log: log, isDirty: true)
        let appearance = AppChoicesQuitAppearance(log: log, hasDraft: true)
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [.proceed, .proceed], appChoicesAnswers: [.proceed])
        #expect(
            flow.run(bar: bar, appearance: appearance, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "ask(appChoices)",
                "appearance.apply", "appChoices.save", "bar.save"
            ])
    }

    /// Input: a clean apps list beside a dirty bar, the bar answering `proceed`. Expected: the bar is asked and saved,
    /// and the apps list is neither asked nor saved. Why: a clean apps list has nothing to save, so asking about it
    /// would be a question with no answer to give.
    @Test("a clean apps list is not asked beside a dirty bar")
    func cleanAppChoicesIsNotAsked() {
        let log = AppChoicesQuitLog()
        let bar = AppChoicesQuitBar(log: log, isDirty: true)
        let appChoices = AppChoicesQuitList(log: log, isDirty: false)
        let flow = makeAppChoicesFlow(log: log, answers: [.proceed], appChoicesAnswers: [])
        #expect(flow.run(bar: bar, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "bar.save"])
    }

    /// Input: no bar, no appearance and a clean apps list. Expected: `.terminate` with an empty log. Why: nothing is
    /// held, so nothing is asked, saved or discarded and the quit goes straight through.
    @Test("a quit with a clean apps list and no other holder terminates without asking")
    func cleanAppChoicesAloneTerminatesWithoutAsking() {
        let log = AppChoicesQuitLog()
        let appChoices = AppChoicesQuitList(log: log, isDirty: false)
        let flow = makeAppChoicesFlow(log: log, answers: [], appChoicesAnswers: [])
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(log.calls.isEmpty)
    }

    /// Input: a dirty apps list and nothing else, answered `proceed`. Expected: `.terminate`, with the question asked
    /// and the save made, in that order. Why: an apps list with changes is a holder of its own, so a quit asks it
    /// even when no bar or appearance is held.
    @Test("an apps list alone is asked and saved, and the quit ends")
    func appChoicesAloneIsAskedAndSaved() {
        let log = AppChoicesQuitLog()
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [], appChoicesAnswers: [.proceed])
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(log.calls == ["ask(appChoices)", "appChoices.save"])
    }

    /// Input: a dirty bar answering `proceed`, and a dirty apps list answering `keepEditing`. Expected: `.cancel`,
    /// and the bar is neither saved nor discarded. Why: the user chose to stay in the app, so the quit stops at the
    /// apps list's question and nothing that came before it is written.
    @Test("keep editing in the apps list cancels the quit and leaves the bar unsaved")
    func keepEditingInAppChoicesCancelsAndLeavesTheBar() {
        let log = AppChoicesQuitLog()
        let bar = AppChoicesQuitBar(log: log, isDirty: true)
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [.proceed], appChoicesAnswers: [.keepEditing])
        #expect(flow.run(bar: bar, appearance: nil, appChoices: appChoices, isSignal: false) == .cancel)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appChoices)"])
    }

    /// Input: a dirty apps list whose question is closed by a signal, which is `aborted`. Expected: `.cancel`, with
    /// the question logged and nothing saved or discarded. Why: `aborted` is no answer about the changes, so the quit
    /// gives up instead of saving or discarding.
    @Test("an apps list question closed by a signal cancels the quit and touches nothing")
    func abortedAppChoicesQuestionCancels() {
        let log = AppChoicesQuitLog()
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [], appChoicesAnswers: [.aborted])
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false) == .cancel)
        #expect(log.calls == ["ask(appChoices)"])
    }

    /// Input: a dirty bar answering `proceed`, and a dirty apps list answering `discard`. Expected: `.terminate`, with
    /// the apps list discarded before the bar is saved. Why: the user threw the apps list's changes away, so that
    /// holder discards its own changes and the bar then saves as it answered.
    @Test("discard in the apps list discards it, and the bar is then saved")
    func discardInAppChoicesDiscardsItBeforeTheBarSaves() {
        let log = AppChoicesQuitLog()
        let bar = AppChoicesQuitBar(log: log, isDirty: true)
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [.proceed], appChoicesAnswers: [.discard])
        #expect(flow.run(bar: bar, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appChoices)",
                "appChoices.discard", "bar.save"
            ])
    }

    /// Input: a dirty bar answering `proceed`, and a dirty apps list whose save is refused with a reason. Expected:
    /// `.appChoicesRefused` with that reason, and the bar is not saved. Why: a refused apps list save stops the quit
    /// before the bar is written, and the outcome carries the apps list's own reason, since no bar question is to name.
    @Test("a refused apps list save refuses the quit with its reason, and the bar is not saved")
    func refusedAppChoicesSaveRefusesTheQuit() {
        let log = AppChoicesQuitLog()
        let bar = AppChoicesQuitBar(log: log, isDirty: true)
        let appChoices = AppChoicesQuitList(
            log: log, isDirty: true, saveResult: .refused(reason: "The apps list did not save."))
        let flow = makeAppChoicesFlow(log: log, answers: [.proceed], appChoicesAnswers: [.proceed])
        let outcome = flow.run(bar: bar, appearance: nil, appChoices: appChoices, isSignal: false)
        #expect(outcome == .appChoicesRefused(reason: "The apps list did not save."))
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appChoices)",
                "appChoices.save"
            ])
    }

    /// Input: a dirty appearance whose apply is refused, with a dirty apps list answering `proceed`. Expected:
    /// `.refused(.appearance)` with the appearance's reason, and the apps list is never saved. Why: the appearance is
    /// put in place first, so its refusal ends the quit before the apps list is touched.
    @Test("a refused appearance stops the quit before the apps list is saved")
    func refusedAppearanceStopsBeforeAppChoicesSave() {
        let log = AppChoicesQuitLog()
        let appearance = AppChoicesQuitAppearance(
            log: log, hasDraft: true, applyResult: .refused(reason: "the appearance refused"))
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [.proceed], appChoicesAnswers: [.proceed])
        let outcome = flow.run(bar: nil, appearance: appearance, appChoices: appChoices, isSignal: false)
        #expect(outcome == .refused(.appearance, reason: "the appearance refused"))
        #expect(log.calls == ["ask(appearance)", "ask(appChoices)", "appearance.apply"])
    }

    /// Input: a dirty apps list and a signal quit. Expected: `.terminate` with an empty log. Why: a signal cannot wait,
    /// so it never asks about the apps list and never writes anything on the way out.
    @Test("a signal terminates at once and neither asks nor saves the apps list")
    func signalTerminatesWithoutAskingAppChoices() {
        let log = AppChoicesQuitLog()
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [], appChoicesAnswers: [.proceed])
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: true) == .terminate)
        #expect(log.calls.isEmpty)
    }

    /// Input: `run` called again from inside the apps list's question, on the same flow. Expected: the inner run
    /// gives `.cancel` and asks nothing, `isAsking` is true while the question is open, and the outer run then saves
    /// once and terminates. Why: a second quit while the apps list is asking would ask about the same changes twice.
    @Test("a second quit from inside the apps list question cancels at once and asks nothing")
    func secondQuitFromInsideTheAppChoicesQuestionCancels() {
        let log = AppChoicesQuitLog()
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let box = AppChoicesFlowBox()
        var askingWhileAsked = false
        var innerOutcome: QuitOutcome?
        let flow = QuitFlow(
            ask: { _ in .aborted },
            askAppChoices: {
                log.record("ask(appChoices)")
                askingWhileAsked = box.flow?.isAsking == true
                innerOutcome = box.flow?.run(
                    bar: nil, appearance: nil, appChoices: appChoices, isSignal: false)
                return .proceed
            })
        box.flow = flow
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(askingWhileAsked, "isAsking was false while the apps list question was open")
        #expect(
            innerOutcome == .cancel, "the run inside the question gave \(String(describing: innerOutcome))")
        #expect(log.calls == ["ask(appChoices)", "appChoices.save"])
        #expect(!flow.isAsking, "isAsking is still true after run returned")
    }

    /// Input: a flow built with only the bar and appearance question, as the quit was built before the apps list, with
    /// a dirty bar. Expected: `.terminate`, the bar saved, and no apps list question asked. Why: the flow with no apps
    /// list given asks no apps list question, so the bar-only quit reads as it did.
    @Test("a flow built without an apps list question asks only the bar")
    func flowWithoutAppChoicesAsksOnlyTheBar() {
        let log = AppChoicesQuitLog()
        let bar = AppChoicesQuitBar(log: log, isDirty: true)
        let flow = QuitFlow { question in
            log.record(appChoicesCallText(question))
            return .proceed
        }
        #expect(flow.run(bar: bar, appearance: nil, isSignal: false) == .terminate)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "bar.save"])
    }
}

/// A quit with a standing stop on the apps list: Discard always goes on, and the next quit asks again. The fakes are
/// the ones above, so the stop is the apps list's own.
@Suite("A quit with a standing stop on the apps list asks again, and Discard always goes on")
struct QuitFlowStandingStopTests {
    /// Input: a dirty bar answering `proceed`, and a dirty apps list that holds a standing stop, so its last save did
    /// not finish, answering `discard`. Expected: `.terminate`, the apps list discarded and then the bar saved, and the
    /// apps list's save never called. Why: Discard always lets the quit go on, even while a stop stands, so a stop
    /// never keeps the user in the app.
    @Test("discard lets the quit go on while a standing stop holds the apps list")
    func discardLetsTheQuitGoOnWithAStandingStop() {
        let log = AppChoicesQuitLog()
        let bar = AppChoicesQuitBar(log: log, isDirty: true)
        let appChoices = AppChoicesQuitList(
            log: log, isDirty: true, saveResult: .refused(reason: "The apps list did not save."))
        let flow = makeAppChoicesFlow(log: log, answers: [.proceed], appChoicesAnswers: [.discard])
        #expect(flow.run(bar: bar, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appChoices)",
                "appChoices.discard", "bar.save"
            ])
    }

    /// Input: the same flow run twice over a standing stop, the first quit answering `keepEditing` and the second
    /// `discard`. Expected: `.cancel` and then `.terminate`, with the apps list asked both times and discarded once.
    /// Why: Keep Editing keeps the stop, so the next quit asks again, and Discard then lets it go on.
    @Test("keep editing keeps the stop, so the next quit asks again and Discard lets it go on")
    func keepEditingKeepsTheStopAndTheNextQuitAsks() {
        let log = AppChoicesQuitLog()
        let appChoices = AppChoicesQuitList(log: log, isDirty: true)
        let flow = makeAppChoicesFlow(log: log, answers: [], appChoicesAnswers: [.keepEditing, .discard])
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false) == .cancel)
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(log.calls == ["ask(appChoices)", "ask(appChoices)", "appChoices.discard"])
    }

    /// Input: a standing stop, a first quit whose Save is refused, and a second quit answering `discard`. Expected: the
    /// first gives `.appChoicesRefused` with the reason, and the second `.terminate` after asking the apps list again.
    /// Why: a refused save stops only the quit that asked, so the next quit asks again and Discard can let it go on.
    @Test("a refused save stops one quit, and the next quit asks again and can go on by Discard")
    func refusedSaveStopsOneQuitAndTheNextAsksAgain() {
        let log = AppChoicesQuitLog()
        let appChoices = AppChoicesQuitList(
            log: log, isDirty: true, saveResult: .refused(reason: "The apps list did not save."))
        let flow = makeAppChoicesFlow(log: log, answers: [], appChoicesAnswers: [.proceed, .discard])
        #expect(
            flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false)
                == .appChoicesRefused(reason: "The apps list did not save."))
        #expect(flow.run(bar: nil, appearance: nil, appChoices: appChoices, isSignal: false) == .terminate)
        #expect(log.calls == ["ask(appChoices)", "appChoices.save", "ask(appChoices)", "appChoices.discard"])
    }
}

/// The order of every call a quit makes in these tests, as strings, shared by the holders and the questions.
private final class AppChoicesQuitLog {
    private(set) var calls: [String] = []

    func record(_ call: String) {
        calls.append(call)
    }
}

/// Stands in for the bar. Every call is recorded, and its save gives the result the test asks for.
private final class AppChoicesQuitBar: QuitBarDraft {
    private let log: AppChoicesQuitLog
    let source = QuitBarSource.editBar
    private let isDirty: Bool

    init(log: AppChoicesQuitLog, isDirty: Bool) {
        self.log = log
        self.isDirty = isDirty
    }

    var hasUnsavedChanges: Bool {
        log.record("bar.hasUnsavedChanges")
        return isDirty
    }

    func settle() {
        log.record("bar.settle")
    }

    func save() -> QuitSaveResult {
        log.record("bar.save")
        return .finished
    }

    func discard() {
        log.record("bar.discard")
    }
}

/// Stands in for the appearance. It records `apply()` and `discard()` and gives the result the test asks for.
private final class AppChoicesQuitAppearance: QuitAppearanceDraft {
    private let log: AppChoicesQuitLog
    private let hasDraft: Bool
    private let applyResult: QuitSaveResult

    init(log: AppChoicesQuitLog, hasDraft: Bool, applyResult: QuitSaveResult = .finished) {
        self.log = log
        self.hasDraft = hasDraft
        self.applyResult = applyResult
    }

    var hasUnappliedDraft: Bool {
        hasDraft
    }

    func apply() -> QuitSaveResult {
        log.record("appearance.apply")
        return applyResult
    }

    func discard() {
        log.record("appearance.discard")
    }
}

/// Stands in for the apps list. It records its save and its discard, and its save gives the result the test asks for.
private final class AppChoicesQuitList: QuitAppChoicesDraft {
    private let log: AppChoicesQuitLog
    private let isDirty: Bool
    private let saveResult: QuitSaveResult

    init(log: AppChoicesQuitLog, isDirty: Bool, saveResult: QuitSaveResult = .finished) {
        self.log = log
        self.isDirty = isDirty
        self.saveResult = saveResult
    }

    var hasUnsavedChanges: Bool {
        isDirty
    }

    func save() -> QuitSaveResult {
        log.record("appChoices.save")
        return saveResult
    }

    func discard() {
        log.record("appChoices.discard")
    }
}

/// Holds the flow while its own question closure runs, so the closure can run the same flow again.
private final class AppChoicesFlowBox {
    var flow: QuitFlow?
}

/// A flow that records each question in `log` and gives the answers in order. The bar and appearance questions take
/// `answers`, and the apps list question takes `appChoicesAnswers`. When the answers run out it gives `.aborted`, so a
/// flow that asks too many questions shows up in the log instead of being answered by accident.
private func makeAppChoicesFlow(
    log: AppChoicesQuitLog, answers: [QuitAnswer], appChoicesAnswers: [QuitAnswer]
) -> QuitFlow {
    var remaining = answers
    var remainingAppChoices = appChoicesAnswers
    return QuitFlow(
        ask: { question in
            log.record(appChoicesCallText(question))
            guard !remaining.isEmpty else { return .aborted }
            return remaining.removeFirst()
        },
        askAppChoices: {
            log.record("ask(appChoices)")
            guard !remainingAppChoices.isEmpty else { return .aborted }
            return remainingAppChoices.removeFirst()
        })
}

/// The log text of a question about the bar or the appearance, written out here so the log does not depend on how an
/// enum prints itself.
private func appChoicesCallText(_ question: QuitQuestion) -> String {
    switch question {
    case .bar(let source):
        let name = source == .editBar ? "editBar" : "functions"
        return "ask(bar(\(name)))"
    case .appearance:
        return "ask(appearance)"
    }
}
