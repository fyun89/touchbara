import Foundation
import TouchbaraCore

/// Which bar a quit question is about. The bar question carries its source, so a question and a refusal can name the
/// bar that stopped the quit. Pure.
public enum QuitBarSource: Equatable, Sendable {
    /// The edit bar over the config file.
    case editBar
    /// The bar of the Functions tab.
    case functions
}

/// What a quit asks about. Pure. A quit asks only about a holder that holds something.
public enum QuitQuestion: Equatable, Sendable {
    /// Whether the bar with this source keeps its changes.
    case bar(QuitBarSource)
    /// Whether the appearance keeps its unapplied draft.
    case appearance
}

/// What a question gets back. Pure.
public enum QuitAnswer: Equatable, Sendable {
    /// Put the changes in place: apply the appearance, or save the bar.
    case proceed
    /// Throw the changes away.
    case discard
    /// Stay in the app. The quit stops at this question and nothing is touched.
    case keepEditing
    /// The question was closed with no answer, as an alert closed by a signal is. It is not an answer about the
    /// changes, so the quit gives up instead of saving or discarding.
    case aborted
}

/// What a holder's save says to a quit. Pure. `finished` lets the quit go on, and a refusal is the reason it reports.
public enum QuitSaveResult: Equatable, Sendable {
    /// The changes are in place, or there was nothing to put in place.
    case finished
    /// The changes could not be put in place, and `reason` says why. A quit cannot fix that, so it refuses.
    case refused(reason: String)

    /// What `outcome` says to a quit. A save that left the config file holding the draft is finished; any other save
    /// cannot be fixed during a quit, so it refuses with the words the quit shows.
    public static func after(_ outcome: EditSaveOutcome, fileURL: URL) -> QuitSaveResult {
        switch outcome {
        case .unchanged, .written:
            return .finished
        case .draftWritten:
            return .refused(reason: draftRefusal(outcome, fileURL: fileURL))
        case .failed(let message):
            return .refused(reason: message)
        }
    }

    /// The words a draft written beside the config file refuses with: the note the edit save report gives for the same
    /// outcome, so a quit and the menu say the same thing in the same words. A report with no note falls back to a
    /// plain line of its own, so a quit always refuses with something to show and never stops the app.
    private static func draftRefusal(_ outcome: EditSaveOutcome, fileURL: URL) -> String {
        let report = EditSaveReport.after(outcome, fileURL: fileURL, stayOnFailure: true)
        if case .leave(let note) = report, let note, !note.isEmpty {
            return note
        }
        return "The changes were written beside \(fileURL.lastPathComponent), and that file was not changed."
    }
}

/// How a quit ends. Pure.
public enum QuitOutcome: Equatable, Sendable {
    /// The app ends.
    case terminate
    /// The quit stopped: the user stayed in the app, or a second quit ran while another was already asking.
    case cancel
    /// A holder refused, `reason` is what it said, and the question names the holder that refused.
    case refused(QuitQuestion, reason: String)
    /// The apps list refused its save, and `reason` is what it said. The apps list is not a question, so its refusal
    /// has a case of its own.
    case appChoicesRefused(reason: String)
}

/// A bar that can hold changes a quit has to deal with, so the flow never has to know which of the two bars it holds.
public protocol QuitBarDraft: AnyObject {
    /// Which bar this is, so the question and a refusal can name it.
    var source: QuitBarSource { get }

    /// True when the bar holds changes that are not in the config file. Read once per quit, after `settle()`.
    var hasUnsavedChanges: Bool { get }

    /// Ends an open name edit and cancels a drag or a resize. Called before `hasUnsavedChanges` is read, so the read
    /// sees the changes a drag made.
    func settle()

    /// Writes the changes to the config file, and says what came of it.
    func save() -> QuitSaveResult

    /// Throws the changes away.
    func discard()
}

/// An appearance draft a quit has to deal with. The Functions tab holds it, so the flow never has to know about a
/// window.
public protocol QuitAppearanceDraft: AnyObject {
    /// True when the tab holds a draft that was not applied.
    var hasUnappliedDraft: Bool { get }

    /// Puts the draft in place, and says what came of it. Called before the bar saves, so the file the bar writes
    /// holds both changes.
    func apply() -> QuitSaveResult

    /// Throws the draft away.
    func discard()
}

/// The apps list's held changes a quit has to deal with. The General tab holds them, so the flow never has to know
/// about a window or a table.
public protocol QuitAppChoicesDraft: AnyObject {
    /// True when the apps list holds changes not yet in the config file. Read once per quit, with the other holders.
    var hasUnsavedChanges: Bool { get }

    /// Writes the changes to the config file, and says what came of it.
    func save() -> QuitSaveResult

    /// Throws the changes away.
    func discard()
}

/// The steps between "Quit" and the app ending: it asks only the holders that hold something, in one order, puts the
/// changes in place only after the last question, and reports what stopped it. It keeps one thing, `isAsking`, so a
/// second quit can tell that one is already asking.
public final class QuitFlow {
    /// True while a question is open. A quit that runs while it is true is a second quit, and it gives up at once
    /// rather than ask about the same holders twice or save them twice.
    public private(set) var isAsking = false

    /// Gives the answer to each question, through the alert the app puts up.
    private let ask: (QuitQuestion) -> QuitAnswer
    /// Gives the answer to the apps list's question, through the alert the app puts up. The apps list is not a
    /// `QuitQuestion`, so the questions of the other holders keep their own type.
    private let askAppChoices: () -> QuitAnswer

    /// A flow that answers through `ask` and `askAppChoices`. The flow holds the order and the decisions; the alerts
    /// hold only the words.
    public init(ask: @escaping (QuitQuestion) -> QuitAnswer, askAppChoices: @escaping () -> QuitAnswer) {
        self.ask = ask
        self.askAppChoices = askAppChoices
    }

    /// A flow for the bar and the appearance only. It has no apps list question, so a run given an apps list with
    /// changes stops with a failure rather than answering for the user.
    public convenience init(ask: @escaping (QuitQuestion) -> QuitAnswer) {
        self.init(
            ask: ask,
            askAppChoices: {
                preconditionFailure("the apps list question was asked of a flow built without one")
            })
    }

    /// What a quit ends with. A signal terminates at once, because it cannot wait and must write nothing on the way
    /// out. A quit that runs while another is asking cancels at once and touches nothing. The apps list is optional,
    /// so a flow for the bar and the appearance alone passes none.
    public func run(
        bar: (any QuitBarDraft)?, appearance: (any QuitAppearanceDraft)?,
        appChoices: (any QuitAppChoicesDraft)? = nil, isSignal: Bool
    ) -> QuitOutcome {
        guard !isAsking else {
            return .cancel
        }
        isAsking = true
        defer { isAsking = false }
        guard !isSignal else {
            return .terminate
        }
        let held = QuitHeld.read(bar: bar, appearance: appearance, appChoices: appChoices)
        guard let decisions = decisionsAfter(bar: bar, held: held) else {
            return .cancel
        }
        return putChangesInPlace(
            bar: bar, appearance: appearance, appChoices: appChoices, decisions: decisions)
    }

    /// Asks the questions of the holders that hold something: the bar first, because it is the thing being saved, then
    /// the appearance, then the apps list. A holder that holds nothing is not asked at all. Returns nil as soon as an
    /// answer says nothing about the changes, so the question after it is never asked and nothing is touched.
    private func decisionsAfter(bar: (any QuitBarDraft)?, held: QuitHeld) -> QuitDecisions? {
        var decisions = QuitDecisions(bar: nil, appearance: nil, appChoices: nil)
        if let bar, held.barIsDirty {
            guard let decision = decisionOf(ask(.bar(bar.source))) else { return nil }
            decisions.bar = decision
        }
        if held.appearanceIsDirty {
            guard let decision = decisionOf(ask(.appearance)) else { return nil }
            decisions.appearance = decision
        }
        if held.appChoicesIsDirty {
            guard let decision = decisionOf(askAppChoices()) else { return nil }
            decisions.appChoices = decision
        }
        return decisions
    }

    /// Puts the changes in place after the last question: the appearance first, so the file the bar writes holds both
    /// changes, then the apps list, and then the bar, which writes last. Each holder gets the method that matches its
    /// own answer, and a refusal ends the quit before the next holder is touched.
    private func putChangesInPlace(
        bar: (any QuitBarDraft)?, appearance: (any QuitAppearanceDraft)?,
        appChoices: (any QuitAppChoicesDraft)?,
        decisions: QuitDecisions
    ) -> QuitOutcome {
        if let appearance, let decision = decisions.appearance {
            if case .refused(let reason) = carry(decision, appearance: appearance) {
                return .refused(.appearance, reason: reason)
            }
        }
        if let appChoices, let decision = decisions.appChoices {
            if case .refused(let reason) = carry(decision, appChoices: appChoices) {
                return .appChoicesRefused(reason: reason)
            }
        }
        if let bar, let decision = decisions.bar {
            if case .refused(let reason) = carry(decision, bar: bar) {
                return .refused(.bar(bar.source), reason: reason)
            }
        }
        return .terminate
    }

    /// Puts the appearance's decision in place: `.save` applies the draft and keeps what applying said, and `.discard`
    /// throws the draft away, which cannot refuse.
    private func carry(_ decision: QuitDecision, appearance: any QuitAppearanceDraft) -> QuitSaveResult {
        switch decision {
        case .save:
            return appearance.apply()
        case .discard:
            appearance.discard()
            return .finished
        }
    }

    /// Puts the bar's decision in place: `.save` writes the changes and keeps what the save said, and `.discard` throws
    /// them away, which cannot refuse.
    private func carry(_ decision: QuitDecision, bar: any QuitBarDraft) -> QuitSaveResult {
        switch decision {
        case .save:
            return bar.save()
        case .discard:
            bar.discard()
            return .finished
        }
    }

    /// Puts the apps list's decision in place: `.save` writes the changes and keeps what the save said, and `.discard`
    /// throws them away, which cannot refuse.
    private func carry(_ decision: QuitDecision, appChoices: any QuitAppChoicesDraft) -> QuitSaveResult {
        switch decision {
        case .save:
            return appChoices.save()
        case .discard:
            appChoices.discard()
            return .finished
        }
    }
}

/// A sheet a quit can leave on screen. Pure.
public enum QuitSheet: Equatable, Sendable {
    /// No sheet is up.
    case none
    /// A sheet that shows something but asks nothing.
    case harmless
    /// The button builder sheet, and whether the bar it builds holds changes.
    case buttonBuilder(hasChanges: Bool)
    /// The sheet that asks whether to leave.
    case leaveQuestion
}

/// Which sheets hold a quit. Pure. A quit must not end while a question is on screen and unanswered.
public enum QuitSheetRule {
    /// True when the quit must be cancelled so the user sees `sheet`. Only a sheet that asks something holds a quit,
    /// and only while the session is running: once the session ends the app cannot wait for an answer anyway.
    public static func cancelsQuit(_ sheet: QuitSheet, isSessionEnd: Bool) -> Bool {
        guard !isSessionEnd else { return false }
        switch sheet {
        case .none, .harmless:
            return false
        case .buttonBuilder(let hasChanges):
            return hasChanges
        case .leaveQuestion:
            return true
        }
    }
}

/// When the edit popup shows. Pure.
public enum EditPopupVisibility {
    /// True only when edit mode is on and the bar is not hidden. The popup is part of edit mode, and a hidden bar
    /// hides the popup with the rest of the bar.
    public static func isVisible(isEditing: Bool, barHidden: Bool) -> Bool {
        isEditing && !barHidden
    }
}

/// What the holders hold when a run starts. Each holder is read once per run, so the questions asked are the questions
/// about what was read, and a clean bar is still settled and read once, like any other bar.
private struct QuitHeld {
    let barIsDirty: Bool
    let appearanceIsDirty: Bool
    let appChoicesIsDirty: Bool

    /// Reads the holders: settles the bar and then reads it, and reads the appearance and the apps list once each. A
    /// holder that is not there holds nothing.
    static func read(
        bar: (any QuitBarDraft)?, appearance: (any QuitAppearanceDraft)?,
        appChoices: (any QuitAppChoicesDraft)?
    ) -> QuitHeld {
        let barIsDirty = bar.map { dirtyAfterSettling($0) } ?? false
        let appearanceIsDirty = appearance?.hasUnappliedDraft ?? false
        let appChoicesIsDirty = appChoices?.hasUnsavedChanges ?? false
        return QuitHeld(
            barIsDirty: barIsDirty, appearanceIsDirty: appearanceIsDirty, appChoicesIsDirty: appChoicesIsDirty
        )
    }

    /// Ends an open name edit or a drag first, then reads the changes: a drag can make changes a read that runs before
    /// the settle would miss.
    private static func dirtyAfterSettling(_ bar: any QuitBarDraft) -> Bool {
        bar.settle()
        return bar.hasUnsavedChanges
    }
}

/// What a holder does with the answer it was given. Pure.
private enum QuitDecision {
    /// Puts the changes in place: applies the appearance, or saves the bar.
    case save
    /// Throws the changes away.
    case discard
}

/// The decisions of the holders that were asked, kept apart, so each holder gets the method that matches its own
/// answer and the order of the last step never changes with the answers.
private struct QuitDecisions {
    var bar: QuitDecision?
    var appearance: QuitDecision?
    var appChoices: QuitDecision?
}

/// The decision an answer gives, or nil when the answer says nothing about the changes: the user stays in the app, or
/// the question was closed with no answer.
private func decisionOf(_ answer: QuitAnswer) -> QuitDecision? {
    switch answer {
    case .proceed:
        return .save
    case .discard:
        return .discard
    case .keepEditing, .aborted:
        return nil
    }
}
