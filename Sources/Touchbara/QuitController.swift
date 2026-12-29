import AppKit
import TouchbaraSystem

/// The one place a quit is decided. The app delegate asks `reply()` when AppKit says the app is about to
/// terminate, and the answer is either to end now or to stay in the app.
/// A quit first reads its reason: a session end (a logout, a restart or a shut down) never waits, and a
/// reason arrives with the first Apple event, before anything else can run an event loop. A quit that came
/// from a signal ends at once, because a signal cannot wait. While a sheet that asks something is on screen
/// the quit is cancelled and that sheet is brought to the front, so the user sees the question instead of
/// losing it. Only then does the flow run: it asks about the bars, the appearance and the apps list that hold
/// changes, and puts those changes in place after the last question. A save that did not finish shows why the
/// app did not quit, and a quit that stops gives the key focus back to the last holder that was asked.
/// Main thread only, like NSAlert and NSApp.
final class QuitController {
    /// The edit bar over the config file, whose draft a quit asks about while edit mode is on.
    private let edit: EditModeController
    /// The Functions tab session, which holds the bar's draft while the edit bar is not open.
    private let functions: FunctionsSessionController
    /// The Settings window, which answers what its tabs hold and comes forward for the questions about them.
    private let settings: SettingsWindowController
    /// Why the config file cannot be used right now, or nil. Handed to the appearance adapter, which reads it
    /// after an apply that did not finish.
    private let fileProblem: () -> String?
    /// Gives the key focus back to the edit bar after a quit that did not happen.
    private let returnKeyToEditBar: () -> Void
    /// True once a shutdown signal has arrived. A quit after it ends at once, without asking.
    private var isSignalQuit = false
    /// True while this controller runs an alert. A signal closing one aborts the modal loop instead of
    /// waiting for the user, since the loop is not a callout of the signal.
    private var isAlertOpen = false
    /// The question the quit asked last, so a quit that stops knows where the key focus goes back to.
    private var lastAsked: LastAsked?
    /// The decisions of a quit. It is built on the first quit, and its answers come from `ask` and `askAppChoices`,
    /// which put the questions on screen.
    private lazy var flow = QuitFlow(
        ask: { [unowned self] question in self.ask(question) },
        askAppChoices: { [unowned self] in self.askAppChoices() })

    /// A quit controller over the two bars, the Settings window, the reason of a refused apply and the way
    /// back to the edit bar. It keeps no state of its own beyond a quit in flight, so it is built once and
    /// answers every quit request of the session.
    init(
        edit: EditModeController, functions: FunctionsSessionController, settings: SettingsWindowController,
        fileProblem: @escaping () -> String?, returnKeyToEditBar: @escaping () -> Void
    ) {
        self.edit = edit
        self.functions = functions
        self.settings = settings
        self.fileProblem = fileProblem
        self.returnKeyToEditBar = returnKeyToEditBar
    }

    /// What the app delegate answers to `applicationShouldTerminate`: end now, or cancel. Call it once per
    /// quit request. The reason is read first, before anything here can run an event loop, then a signal ends
    /// at once, then a quit that arrives while a question is open is cancelled at once, then a sheet
    /// that asks something holds the quit, and only then does the flow ask.
    func reply() -> NSApplication.TerminateReply {
        let isSessionEnd = QuitReason.isSessionEnd()
        if isSignalQuit {
            return .terminateNow
        }
        // A second quit while a question is open is ignored, so it never reaches `returnKey`, which would
        // take the key focus under the open alert and clear the remembered question.
        if flow.isAsking {
            return .terminateCancel
        }
        if QuitSheetRule.cancelsQuit(settings.quitSheet, isSessionEnd: isSessionEnd) {
            NSApp.activate()
            settings.bringToFrontForQuit()
            return .terminateCancel
        }
        let outcome = flow.run(
            bar: barDraft(), appearance: appearanceDraft(), appChoices: appChoicesDraft(), isSignal: false)
        return replyOf(outcome)
    }

    /// A shutdown signal arrived. It is marked first, so the reply of the terminate that follows ends at
    /// once, an open alert is closed from under its own loop, and the app is then asked to terminate.
    /// `abortModal` is the documented way to stop a modal loop from code that is not a callout of it: the
    /// alert's `runModal` comes back as `.abort`, which reads as no answer, so the flow gives up and
    /// applies nothing.
    func signalArrived() {
        isSignalQuit = true
        if isAlertOpen {
            NSApp.abortModal()
        }
        NSApp.terminate(nil)
    }

    /// What the flow's outcome says to the app delegate. A signal that arrived while the flow ran ends the
    /// app whatever the outcome, since it came in through an open alert and changed nothing. A save that
    /// refused shows why the app did not quit, and every quit that stops gives the key focus back.
    private func replyOf(_ outcome: QuitOutcome) -> NSApplication.TerminateReply {
        if isSignalQuit {
            return .terminateNow
        }
        switch outcome {
        case .terminate:
            return .terminateNow
        case .cancel:
            returnKey()
            return .terminateCancel
        case .refused(_, let reason), .appChoicesRefused(let reason):
            showDidNotQuit(reason: reason)
            returnKey()
            return .terminateCancel
        }
    }

    /// The alert of a quit that did not happen, after the app is activated so the alert is seen by the user
    /// whose app is in front. Its answer is not read: there is nothing left to decide.
    private func showDidNotQuit(reason: String) {
        NSApp.activate()
        _ = runModal(QuitAlerts.makeDidNotQuit(reason: reason))
    }

    /// The bar the quit asks about: the edit bar while edit mode is on, and the Functions tab otherwise,
    /// since the tab is read-only while the edit bar is open and so only one of them can hold changes.
    private func barDraft() -> any QuitBarDraft {
        if edit.isEditing {
            return EditBarQuitDraft(edit: edit)
        }
        return FunctionsQuitDraft(session: functions)
    }

    /// The appearance the quit asks about, or nil while the Settings window was never built or another tab shows. It is
    /// never built here, since a quit has no right to open the window to look at it.
    private func appearanceDraft() -> (any QuitAppearanceDraft)? {
        settings.shownAppearanceHolder.map { AppearanceQuitDraft(holder: $0, fileProblem: fileProblem) }
    }

    /// The apps list the quit asks about, or nil while the Settings window was never built. Like the appearance, it is
    /// never built here, and it is asked about from any tab.
    private func appChoicesDraft() -> (any QuitAppChoicesDraft)? {
        settings.appChoicesHolder.map { AppChoicesQuitDraft(holder: $0) }
    }

    /// The answer to `question`: the app is activated first, so an alert of an accessory app does not open
    /// behind the app in front, and the Settings window comes forward for every question but the edit bar's,
    /// which moves no window. The question is remembered, so a quit that stops knows where the key goes back.
    private func ask(_ question: QuitQuestion) -> QuitAnswer {
        lastAsked = .question(question)
        NSApp.activate()
        switch question {
        case .bar(.editBar):
            break
        default:
            settings.bringToFrontForQuit()
        }
        return QuitAlerts.answer(for: runModal(QuitAlerts.makeQuestion(question)))
    }

    /// The answer to the apps list's question, asked the way the holders' questions are: the app is activated, the Settings
    /// window comes forward since the list is in it, and the question is remembered for the key focus.
    private func askAppChoices() -> QuitAnswer {
        lastAsked = .appChoices
        NSApp.activate()
        settings.bringToFrontForQuit()
        return QuitAlerts.answer(for: runModal(QuitAlerts.makeAppChoicesQuestion()))
    }

    /// Runs `alert` as the answer to a question, marked as open for the duration, so a signal that arrives
    /// while it is up can close it.
    private func runModal(_ alert: NSAlert) -> NSApplication.ModalResponse {
        isAlertOpen = true
        defer { isAlertOpen = false }
        return alert.runModal()
    }

    /// Gives the key focus back to where the user was, by the question the quit asked last: the edit bar for its own
    /// question, the Settings window for the Functions, appearance and apps list questions, and nothing at all when no
    /// question was asked, as a second quit has none.
    private func returnKey() {
        switch lastAsked {
        case .question(.bar(.editBar)):
            returnKeyToEditBar()
        case .question(.bar(.functions)), .question(.appearance), .appChoices:
            settings.returnKeyAfterQuit()
        case nil:
            break
        }
        lastAsked = nil
    }
}

/// The question a quit asked last. The bar and appearance questions are `QuitQuestion`s, and the apps list question is
/// not one, since the flow asks it through its own closure. Main thread only.
private enum LastAsked {
    /// One of the bar and appearance questions.
    case question(QuitQuestion)
    /// The apps list's question.
    case appChoices
}

/// The reason of a quit, read from the Apple event that carries it. A quit that comes from the session
/// ending rather than from the user ends its app without waiting, since the session will not wait for an
/// answer. Main thread only.
private enum QuitReason {
    /// The Apple event attribute that carries the reason of a quit: 'why?'.
    private static let quitReasonKeyword: AEKeyword = 0x7768_793F
    /// A logout, 'logo'.
    private static let logOut: UInt32 = 0x6C6F_676F
    /// A logout that goes on with the apps, 'rlgo'.
    private static let logOutRestart: UInt32 = 0x726C_676F
    /// A restart, 'rest'.
    private static let restart: UInt32 = 0x7265_7374
    /// A restart that goes on with the apps, 'rrst'.
    private static let restartAgain: UInt32 = 0x7272_7374
    /// A shut down, 'shut'.
    private static let shutDown: UInt32 = 0x7368_7574
    /// A shut down that goes on with the power off, 'rsdn'.
    private static let shutDownAndRestart: UInt32 = 0x7273_646E

    /// True when the quit is the end of the session: the user logged out, restarted or shut the Mac down.
    /// No event, no attribute or any other value is a quit the user asked for, a Command-Q included. The
    /// codes are written as numbers because the SDK's own constants import with differing integer types, and
    /// the code of the event is cut to fit the width these codes have.
    static func isSessionEnd() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
            let reason = event.attributeDescriptor(forKeyword: quitReasonKeyword)
        else {
            return false
        }
        let codes = [logOut, logOutRestart, restart, restartAgain, shutDown, shutDownAndRestart]
        return codes.contains(UInt32(truncatingIfNeeded: reason.enumCodeValue))
    }
}
