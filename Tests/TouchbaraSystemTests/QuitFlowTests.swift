import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

// The quit flow: what happens between "Quit" and the app ending. A quit asks only the holders that hold something,
// settles the bar before it looks for changes, applies the appearance and saves the bar only after the last question,
// and reports what stopped it. It also says what a save means to a quit, which sheets cancel one, and when the edit
// popup shows. Each test names its input, the expected output and why. The fakes are real objects that record the
// order of their calls in one shared log, so one check on the whole log proves both the order and the calls that
// never happened.

/// The order a quit does things in, and the outcome it ends with.
@Suite("A quit asks what is dirty, then applies and saves, and says what stopped it")
struct QuitFlowTests {
    /// Input: `isSignal: true`, with a dirty bar and a dirty appearance. Expected: `.terminate`, and an empty log:
    /// nothing is asked, settled, saved or discarded. Why: a signal is a quit that cannot wait, so it never stops to
    /// ask and never writes anything on the way out.
    @Test("a quit that is a signal terminates at once and touches nothing")
    func signalTerminatesAndTouchesNothing() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.proceed, .proceed])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: true) == .terminate)
        #expect(log.calls.isEmpty, "a signal must not ask, settle, save or discard")
    }

    /// Input: a dirty bar and a dirty appearance, both questions answered `proceed`. Expected: the log reads
    /// `bar.settle`, then the bar's change read, then the bar question, then the appearance question, then
    /// `appearance.apply`, then `bar.save`. Why: an open name edit or a drag must end before the change check, or the
    /// check can miss changes the drag made; the bar is asked first because it is the thing being saved; the
    /// appearance is applied before the bar saves, so the file the bar writes holds both changes.
    @Test("a quit settles the bar before it reads changes, and asks the bar before the appearance")
    func settleComesBeforeTheChangeRead() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.proceed, .proceed])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .terminate)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply", "bar.save"
            ])
    }

    /// Input: a clean bar and a dirty appearance, answered `proceed`. Expected: the bar is settled and read but never
    /// asked, and only the appearance is asked and applied. Why: a clean bar has nothing to save, so asking about it
    /// would be a question with no answer to give.
    @Test("a clean bar is settled and read, but not asked")
    func cleanBarIsNotAsked() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: false)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.proceed])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .terminate)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(appearance)", "appearance.apply"])
    }

    /// Input: a dirty bar and a clean appearance, answered `proceed`. Expected: the bar is asked and saved, and the
    /// appearance is never asked or applied. Why: a clean appearance has nothing to apply, so it is left alone.
    @Test("a clean appearance is not asked and is left alone")
    func cleanAppearanceIsNotAsked() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: false)
        let flow = makeFlow(log: log, answers: [.proceed])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .terminate)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "bar.save"])
    }

    /// Input: a clean bar and a clean appearance. Expected: `.terminate`, and a log with no question in it. Why:
    /// with nothing to save and nothing to apply there is nothing to ask about, so the quit goes straight through.
    @Test("a quit with nothing dirty terminates without asking")
    func nothingDirtyTerminatesWithoutAsking() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: false)
        let appearance = FakeQuitAppearance(log: log, hasDraft: false)
        let flow = makeFlow(log: log, answers: [])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .terminate)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges"])
    }

    /// Input: no bar and no appearance at all. Expected: `.terminate`, and an empty log. Why: there is no holder to
    /// ask, settle, save or discard, so the quit only ends the app.
    @Test("a quit with no holders terminates without asking")
    func noHoldersTerminatesWithoutAsking() {
        let log = QuitCallLog()
        let flow = makeFlow(log: log, answers: [])
        #expect(flow.run(bar: nil, appearance: nil, isSignal: false) == .terminate)
        #expect(log.calls.isEmpty)
    }

    /// Input: a nil bar with a clean appearance, and a clean bar with a nil appearance. Expected: `.terminate` both
    /// times, with no question asked. Why: a clean holder has nothing to ask about, and a holder that is not there
    /// is never asked, saved or discarded.
    @Test("a quit with one holder nil and the other clean terminates without asking")
    func oneHolderNilAndTheOtherCleanTerminates() {
        let first = QuitCallLog()
        let cleanAppearance = FakeQuitAppearance(log: first, hasDraft: false)
        let firstFlow = makeFlow(log: first, answers: [])
        #expect(firstFlow.run(bar: nil, appearance: cleanAppearance, isSignal: false) == .terminate)
        #expect(first.calls.isEmpty)

        let second = QuitCallLog()
        let cleanBar = FakeQuitBar(log: second, isDirty: false)
        let secondFlow = makeFlow(log: second, answers: [])
        #expect(secondFlow.run(bar: cleanBar, appearance: nil, isSignal: false) == .terminate)
        #expect(second.calls == ["bar.settle", "bar.hasUnsavedChanges"])
    }

    /// Input: a dirty bar and a dirty appearance, and the bar answers `keepEditing`. Expected: `.cancel`, no
    /// appearance question, and nothing saved, applied or discarded on either holder. Why: the user chose to stay in
    /// the app, so the quit stops at the first question and leaves both holders exactly as they were.
    @Test("a bar that answers keep editing cancels the quit and touches nothing")
    func barKeepEditingCancelsAndTouchesNothing() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.keepEditing])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .cancel)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))"])
    }

    /// Input: a dirty bar answering `proceed` and a dirty appearance answering `keepEditing`. Expected: `.cancel`, and
    /// the bar was not saved. Why: the bar is saved only after the last question, so an answer given later cancels
    /// the whole quit, not only the holder that answered.
    @Test("an appearance that answers keep editing cancels without saving the bar")
    func appearanceKeepEditingCancelsWithoutSavingTheBar() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.proceed, .keepEditing])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .cancel)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)"
            ])
    }

    /// Input: a dirty bar answering `aborted`, an alert closed by a signal, with a dirty appearance behind it.
    /// Expected: `.cancel`, no appearance question, and nothing touched. Why: `aborted` is not an answer about the
    /// changes, so the quit gives up instead of saving or discarding.
    @Test("a bar question closed by a signal cancels the quit and touches nothing")
    func barAbortedCancelsAndTouchesNothing() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.aborted])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .cancel)
        #expect(log.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))"])
    }

    /// Input: the bar answering `proceed` and the appearance answering `aborted`. Expected: `.cancel`, and the bar was
    /// not saved, applied to or discarded. Why: `aborted` means no answer was given, so the quit stops without
    /// touching either holder.
    @Test("an appearance question closed by a signal cancels without touching the bar")
    func appearanceAbortedCancelsWithoutTouchingTheBar() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.proceed, .aborted])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .cancel)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)"
            ])
    }

    /// Input: both dirty, the bar answering `proceed` and the appearance answering `proceed`, both saves finished.
    /// Expected: `.terminate`, with the log reading `ask(bar(editBar))`, `ask(appearance)`, `appearance.apply`,
    /// `bar.save`. Why: both holders were asked and neither refused, so the app quits after both changes are in place.
    @Test("every proceed applies the appearance and then saves the bar")
    func everyProceedAppliesThenSaves() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.proceed, .proceed])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .terminate)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply", "bar.save"
            ])
    }

    /// Input: both dirty, both questions answered `discard`. Expected: `.terminate`, with `appearance.discard` before
    /// `bar.discard` and nothing applied or saved. Why: the user threw both changes away, so each holder discards its
    /// own draft and the app quits with the config file as it was.
    @Test("every discard discards the appearance and then the bar")
    func everyDiscardDiscardsBothHolders() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(log: log, hasDraft: true)
        let flow = makeFlow(log: log, answers: [.discard, .discard])
        #expect(flow.run(bar: bar, appearance: appearance, isSignal: false) == .terminate)
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.discard", "bar.discard"
            ])
    }

    /// Input: both dirty, one answer `discard` and the other `proceed`, both ways round. Expected: each holder gets
    /// the method that matches its own answer, in the same order: the appearance first, then the bar. Why: an answer
    /// belongs to the holder it was given about, and the order of the last step never changes with the answers.
    @Test("a discard on one holder and a proceed on the other does each its own")
    func mixedAnswersDoEachHolderItsOwn() {
        let first = QuitCallLog()
        let discardingBar = FakeQuitBar(log: first, isDirty: true)
        let applyingAppearance = FakeQuitAppearance(log: first, hasDraft: true)
        let firstFlow = makeFlow(log: first, answers: [.discard, .proceed])
        #expect(
            firstFlow.run(bar: discardingBar, appearance: applyingAppearance, isSignal: false) == .terminate)
        #expect(
            first.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply", "bar.discard"
            ])

        let second = QuitCallLog()
        let savingBar = FakeQuitBar(log: second, isDirty: true)
        let discardingAppearance = FakeQuitAppearance(log: second, hasDraft: true)
        let secondFlow = makeFlow(log: second, answers: [.proceed, .discard])
        #expect(
            secondFlow.run(bar: savingBar, appearance: discardingAppearance, isSignal: false) == .terminate)
        #expect(
            second.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.discard", "bar.save"
            ])
    }

    /// Input: both dirty, both answered `proceed`, and the appearance's `apply()` returns `.refused(reason: "r")`.
    /// Expected: `.refused(.appearance, reason: "r")`, and the bar neither saved nor discarded. Why: applying is the
    /// first step after the last question, so its refusal ends the quit before the bar is touched, and the reason is
    /// the appearance's own so the user sees what went wrong.
    @Test("an appearance that refuses its apply refuses the quit and leaves the bar alone")
    func applyRefusedRefusesTheQuit() {
        let log = QuitCallLog()
        let bar = FakeQuitBar(log: log, isDirty: true)
        let appearance = FakeQuitAppearance(
            log: log, hasDraft: true, applyResult: .refused(reason: "the appearance refused"))
        let flow = makeFlow(log: log, answers: [.proceed, .proceed])
        let outcome = flow.run(bar: bar, appearance: appearance, isSignal: false)
        #expect(outcome == .refused(.appearance, reason: "the appearance refused"))
        #expect(
            log.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply"
            ])
    }

    /// Input: a dirty bar whose `save()` returns `.refused(reason:)`, first from the edit bar and then from the
    /// functions. Expected: `.refused(.bar(source), reason:)` for each, with the question logged as
    /// `ask(bar(editBar))` or `ask(bar(functions))`. Why: the bar's own refusal is the one the quit reports, and the
    /// question carries the holder's source, so the user knows which bar refused.
    @Test("a bar that refuses its save refuses the quit, and the question names the bar")
    func barSaveRefusedRefusesTheQuit() {
        for (source, name) in [(QuitBarSource.editBar, "editBar"), (.functions, "functions")] {
            let log = QuitCallLog()
            let bar = FakeQuitBar(
                log: log, source: source, isDirty: true, saveResult: .refused(reason: "the bar refused"))
            let flow = makeFlow(log: log, answers: [.proceed])
            let outcome = flow.run(bar: bar, appearance: nil, isSignal: false)
            #expect(outcome == .refused(.bar(source), reason: "the bar refused"), "for the \(name) bar")
            #expect(
                log.calls == [
                    "bar.settle", "bar.hasUnsavedChanges", "ask(bar(\(name)))", "bar.save"
                ],
                "the question of a \(name) bar names it")
        }
    }

    /// Input: three quits, one with only a dirty bar, one with only a dirty appearance and one with both, every
    /// question answered `proceed` and every save finished. Expected: `.terminate` each time, each in its own order.
    /// Why: a quit that asked its questions and had nothing refused has nothing left to do but end the app.
    @Test("a quit whose every question is answered and whose saves finish terminates")
    func everyFinishedQuitTerminates() {
        let barOnly = QuitCallLog()
        let dirtyBar = FakeQuitBar(log: barOnly, isDirty: true)
        let barFlow = makeFlow(log: barOnly, answers: [.proceed])
        #expect(barFlow.run(bar: dirtyBar, appearance: nil, isSignal: false) == .terminate)
        #expect(barOnly.calls == ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "bar.save"])

        let appearanceOnly = QuitCallLog()
        let dirtyAppearance = FakeQuitAppearance(log: appearanceOnly, hasDraft: true)
        let appearanceFlow = makeFlow(log: appearanceOnly, answers: [.proceed])
        #expect(appearanceFlow.run(bar: nil, appearance: dirtyAppearance, isSignal: false) == .terminate)
        #expect(appearanceOnly.calls == ["ask(appearance)", "appearance.apply"])

        let bothLog = QuitCallLog()
        let bothBar = FakeQuitBar(log: bothLog, isDirty: true)
        let bothAppearance = FakeQuitAppearance(log: bothLog, hasDraft: true)
        let bothFlow = makeFlow(log: bothLog, answers: [.proceed, .proceed])
        #expect(bothFlow.run(bar: bothBar, appearance: bothAppearance, isSignal: false) == .terminate)
        #expect(
            bothLog.calls == [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply", "bar.save"
            ])
    }

    /// Input: `run` called again from inside its own `ask` closure, on the same flow, for every way a run can end: a
    /// signal, nothing dirty, `keepEditing` and `aborted` on each holder, a refused apply, a refused save and a run
    /// that finishes. Expected: the inner run gives `.cancel` and asks nothing, so the log holds only the outer
    /// questions; `isAsking` is true while a question is open, and false once `run` returns on every one of those
    /// paths. Why: a second quit while the first is asking would ask about the same holders twice and could save them
    /// twice, and a flow left asking would never ask again.
    @Test("a second quit from inside a question cancels at once and asks nothing")
    func secondQuitFromInsideAQuestionCancels() {
        for path in QuitReentryPath.everyPath {
            let log = QuitCallLog()
            let bar = FakeQuitBar(log: log, isDirty: path.barIsDirty, saveResult: path.saveResult)
            let appearance = FakeQuitAppearance(
                log: log, hasDraft: path.appearanceIsDirty, applyResult: path.applyResult)
            var answers = path.answers
            var askedCount = 0
            var isAskingWhileAsked = false
            var innerOutcome: QuitOutcome?
            let box = QuitFlowBox()
            let flow = QuitFlow { question in
                log.record(questionCall(question))
                askedCount += 1
                if askedCount == 1 {
                    isAskingWhileAsked = box.flow?.isAsking == true
                    innerOutcome = box.flow?.run(bar: bar, appearance: appearance, isSignal: false)
                }
                guard !answers.isEmpty else { return .aborted }
                return answers.removeFirst()
            }
            box.flow = flow
            let asks = path.expectedCalls.contains { $0.hasPrefix("ask(") }
            #expect(!flow.isAsking, "\(path.name): a flow that has not run is not asking")
            let outcome = flow.run(bar: bar, appearance: appearance, isSignal: path.isSignal)
            #expect(outcome == path.expected, "\(path.name): the outcome was \(outcome)")
            #expect(!flow.isAsking, "\(path.name): isAsking is still true after run returned")
            #expect(log.calls == path.expectedCalls, "\(path.name): the calls were \(log.calls)")
            if asks {
                #expect(isAskingWhileAsked, "\(path.name): isAsking was false while the question was open")
                #expect(
                    innerOutcome == .cancel,
                    "\(path.name): the run inside ask gave \(String(describing: innerOutcome))")
            } else {
                #expect(
                    innerOutcome == nil,
                    "\(path.name): a run that asks nothing has no question to run a second quit from")
            }
        }
    }
}

/// What a save says to a quit. A save that left the config file holding the draft is finished; any other save cannot
/// be fixed during a quit, so it refuses with the words the quit shows.
@Suite("What a save says to a quit")
struct QuitSaveResultTests {
    private static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")
    private static let draft = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")

    /// Input: `.written` and `.unchanged`. Expected: `.finished` for both. Why: the file now holds the draft, or
    /// already held it, so the quit has nothing to report and goes on to end the app.
    @Test("a save that wrote the file, or that had nothing to write, finishes")
    func writtenOrUnchangedFinishes() {
        #expect(QuitSaveResult.after(.written, fileURL: Self.file) == .finished)
        #expect(QuitSaveResult.after(.unchanged, fileURL: Self.file) == .finished)
    }

    /// Input: `.draftWritten(reason, draft:)` for each `DraftReason`, the same outcome given to
    /// `EditSaveReport.after(_:fileURL:stayOnFailure:)` with `stayOnFailure: true`, and its note taken from
    /// `.leave(note:)`. Expected: `.refused(reason:)` whose reason is that note. Why: the draft went beside the file,
    /// so the quit must say where the changes are, in the words the report uses, and it cannot stay open to fix it.
    @Test("a draft written beside the file refuses with the note the quit report gives")
    func draftWrittenRefusesWithTheNote() throws {
        for reason in [DraftReason.fileChanged, .writeFailed, .readFailed] {
            let outcome = EditSaveOutcome.draftWritten(reason, draft: Self.draft)
            let report = EditSaveReport.after(outcome, fileURL: Self.file, stayOnFailure: true)
            guard case .leave(let note) = report else {
                Issue.record("a draft written beside the file must leave edit mode, got \(report)")
                continue
            }
            let text = try #require(note, "\(reason): the report must name where the changes went")
            #expect(
                QuitSaveResult.after(outcome, fileURL: Self.file) == .refused(reason: text),
                "\(reason): the refusal must carry the note the report gives")
        }
    }

    /// Input: `.failed(message: "m")`. Expected: `.refused(reason: "m")`, the message as it is. Why: the message
    /// already names the file and says why the save failed, so a quit shows it without adding words of its own.
    @Test("a save that failed refuses with the message it failed with")
    func failedRefusesWithItsMessage() {
        let message = "Could not save config.json, and the draft could not be written beside it."
        #expect(
            QuitSaveResult.after(.failed(message: message), fileURL: Self.file)
                == .refused(reason: message))
    }
}

/// Which sheets stop a quit. A quit must not end while a question is on screen and unanswered.
@Suite("Which sheets cancel a quit")
struct QuitSheetRuleTests {
    /// Input: every sheet, with the session ending and with it running. Expected: only `.leaveQuestion` and
    /// `.buttonBuilder(hasChanges: true)` cancel, and only while the session is running. Why: those two sheets ask
    /// the user something, and a quit that ends the app would take the question away with the answer still owed; a
    /// sheet that shows nothing, and any sheet once the session is ending, must not hold the quit.
    @Test("only a sheet with a question cancels a quit, and only while the session is running")
    func onlyAQuestionCancelsAQuit() {
        let cases: [(sheet: QuitSheet, isSessionEnd: Bool, cancels: Bool)] = [
            (.none, false, false),
            (.harmless, false, false),
            (.buttonBuilder(hasChanges: false), false, false),
            (.buttonBuilder(hasChanges: true), false, true),
            (.leaveQuestion, false, true),
            (.none, true, false),
            (.harmless, true, false),
            (.buttonBuilder(hasChanges: false), true, false),
            (.buttonBuilder(hasChanges: true), true, false),
            (.leaveQuestion, true, false)
        ]
        for testCase in cases {
            let cancels = QuitSheetRule.cancelsQuit(testCase.sheet, isSessionEnd: testCase.isSessionEnd)
            #expect(
                cancels == testCase.cancels,
                "\(testCase.sheet), isSessionEnd \(testCase.isSessionEnd): must cancel \(testCase.cancels)")
        }
    }
}

/// When the edit popup shows. It belongs to edit mode, and a hidden bar has nowhere to show it.
@Suite("When the edit popup is visible")
struct EditPopupVisibilityTests {
    /// Input: all four combinations of editing and a hidden bar. Expected: visible only when editing and the bar is
    /// not hidden. Why: the popup is part of edit mode, so it is hidden when edit mode is off, and the bar hides it
    /// with the rest of the bar when the bar is hidden.
    @Test("the popup shows only when edit mode is on and the bar is not hidden")
    func visibleOnlyWhenEditingAndTheBarShows() {
        #expect(EditPopupVisibility.isVisible(isEditing: true, barHidden: false))
        #expect(
            !EditPopupVisibility.isVisible(isEditing: true, barHidden: true),
            "a hidden bar shows no popup")
        #expect(
            !EditPopupVisibility.isVisible(isEditing: false, barHidden: false),
            "no edit mode shows no popup")
        #expect(
            !EditPopupVisibility.isVisible(isEditing: false, barHidden: true),
            "no edit mode and a hidden bar show no popup")
    }
}

/// The order of every call a quit makes, as strings. One log per test, shared by both holders and by the `ask`
/// closure, so one check on the whole array shows the order and every call that must not have happened.
private final class QuitCallLog {
    private(set) var calls: [String] = []

    func record(_ call: String) {
        calls.append(call)
    }
}

/// Stands in for the edit bar. Every call is recorded, `hasUnsavedChanges` can be set by the test and its save gives
/// whatever result the test asks for, so a test can make a holder dirty or let it refuse.
private final class FakeQuitBar: QuitBarDraft {
    private let log: QuitCallLog
    let source: QuitBarSource
    var isDirty: Bool
    var saveResult: QuitSaveResult

    init(
        log: QuitCallLog, source: QuitBarSource = .editBar, isDirty: Bool = false,
        saveResult: QuitSaveResult = .finished
    ) {
        self.log = log
        self.source = source
        self.isDirty = isDirty
        self.saveResult = saveResult
    }

    /// The read the flow makes after `settle()`. It is recorded too, so the log shows that the read came after the
    /// settle and that a clean bar was read once and never asked about.
    var hasUnsavedChanges: Bool {
        log.record("bar.hasUnsavedChanges")
        return isDirty
    }

    func settle() {
        log.record("bar.settle")
    }

    func save() -> QuitSaveResult {
        log.record("bar.save")
        return saveResult
    }

    func discard() {
        log.record("bar.discard")
    }
}

/// Stands in for the appearance. It records `apply()` and `discard()` and gives whatever result the test asks for.
/// Its `hasUnappliedDraft` is not recorded: the contract fixes only that the bar is settled before its own read, so a
/// test says nothing about when the appearance is read.
private final class FakeQuitAppearance: QuitAppearanceDraft {
    private let log: QuitCallLog
    var hasDraft: Bool
    var applyResult: QuitSaveResult

    init(log: QuitCallLog, hasDraft: Bool = false, applyResult: QuitSaveResult = .finished) {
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

/// Holds the flow while its own `ask` closure runs, so the closure can run the same flow again. The closure is written
/// before the flow exists, so it cannot name it directly.
private final class QuitFlowBox {
    var flow: QuitFlow?
}

/// One way a quit run can end, with the holders it is given, the answers its questions get, the results its holders
/// give, and the outcome and the calls the run must produce.
private struct QuitReentryPath {
    let name: String
    let isSignal: Bool
    let barIsDirty: Bool
    let appearanceIsDirty: Bool
    let answers: [QuitAnswer]
    let saveResult: QuitSaveResult
    let applyResult: QuitSaveResult
    let expected: QuitOutcome
    let expectedCalls: [String]

    /// Every way a run can end, each run from inside its first question. The two paths that never ask have no
    /// question to re-enter from, so their log holds no question.
    static let everyPath: [QuitReentryPath] = [
        QuitReentryPath(
            name: "signal", isSignal: true, barIsDirty: true, appearanceIsDirty: true, answers: [],
            saveResult: .finished, applyResult: .finished, expected: .terminate, expectedCalls: []),
        QuitReentryPath(
            name: "nothing dirty", isSignal: false, barIsDirty: false, appearanceIsDirty: false, answers: [],
            saveResult: .finished, applyResult: .finished, expected: .terminate,
            expectedCalls: ["bar.settle", "bar.hasUnsavedChanges"]),
        QuitReentryPath(
            name: "bar keeps editing", isSignal: false, barIsDirty: true, appearanceIsDirty: true,
            answers: [.keepEditing], saveResult: .finished, applyResult: .finished, expected: .cancel,
            expectedCalls: ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))"]),
        QuitReentryPath(
            name: "bar aborted", isSignal: false, barIsDirty: true, appearanceIsDirty: true,
            answers: [.aborted], saveResult: .finished, applyResult: .finished, expected: .cancel,
            expectedCalls: ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))"]),
        QuitReentryPath(
            name: "appearance keeps editing", isSignal: false, barIsDirty: true, appearanceIsDirty: true,
            answers: [.proceed, .keepEditing], saveResult: .finished, applyResult: .finished,
            expected: .cancel,
            expectedCalls: ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)"]),
        QuitReentryPath(
            name: "appearance aborted", isSignal: false, barIsDirty: true, appearanceIsDirty: true,
            answers: [.proceed, .aborted], saveResult: .finished, applyResult: .finished,
            expected: .cancel,
            expectedCalls: ["bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)"]),
        QuitReentryPath(
            name: "apply refused", isSignal: false, barIsDirty: true, appearanceIsDirty: true,
            answers: [.proceed, .proceed], saveResult: .finished,
            applyResult: .refused(reason: "the appearance refused"),
            expected: .refused(.appearance, reason: "the appearance refused"),
            expectedCalls: [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply"
            ]),
        QuitReentryPath(
            name: "save refused", isSignal: false, barIsDirty: true, appearanceIsDirty: true,
            answers: [.proceed, .proceed], saveResult: .refused(reason: "the bar refused"),
            applyResult: .finished, expected: .refused(.bar(.editBar), reason: "the bar refused"),
            expectedCalls: [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply", "bar.save"
            ]),
        QuitReentryPath(
            name: "finished", isSignal: false, barIsDirty: true, appearanceIsDirty: true,
            answers: [.proceed, .proceed], saveResult: .finished, applyResult: .finished,
            expected: .terminate,
            expectedCalls: [
                "bar.settle", "bar.hasUnsavedChanges", "ask(bar(editBar))", "ask(appearance)",
                "appearance.apply", "bar.save"
            ])
    ]
}

/// A flow that records each question it asks in `log` and gives the answers in order, one per question. When the
/// answers run out it gives `.aborted`, so a flow that asks too many questions shows up in the log instead of being
/// answered by accident.
private func makeFlow(log: QuitCallLog, answers: [QuitAnswer]) -> QuitFlow {
    var remaining = answers
    return QuitFlow { question in
        log.record(questionCall(question))
        guard !remaining.isEmpty else { return .aborted }
        return remaining.removeFirst()
    }
}

/// The log text of a question: `ask(bar(editBar))`, `ask(bar(functions))` or `ask(appearance)`. Written out here so
/// the log does not depend on how an enum prints itself.
private func questionCall(_ question: QuitQuestion) -> String {
    switch question {
    case .bar(let source):
        let name = source == .editBar ? "editBar" : "functions"
        return "ask(bar(\(name)))"
    case .appearance:
        return "ask(appearance)"
    }
}
