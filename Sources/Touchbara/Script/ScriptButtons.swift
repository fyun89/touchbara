import Foundation
import TouchbaraCore
import TouchbaraSystem

/// The script side of the app, on the main actor: the switch and the approvals in local preferences, the one runner
/// that starts a script, and the running line of each button. Every decision is a tested unit
/// in `TouchbaraCore` or `TouchbaraSystem`, and this class only carries them out.
final class ScriptButtons: ScriptSettingsHost {
    /// The switch and the approvals, kept in local preferences and never in config.json.
    private let store: UserDefaultsScriptApprovalStore
    private let inspector: ScriptFileInspector
    private let recorder: ScriptApprovalRecorder
    /// The runner, or nil when this account's environment could not be built. Then no script ever runs (fail closed).
    private let runner: ScriptRunner?
    /// The runs held on the bar, one per button id, each held by the press that started it.
    private var ledger = ScriptRunLedger()
    /// Redraws the bar: the switch, an approval, a run that began or ended, and a press that was refused.
    var onRedraw: () -> Void = {}
    /// Writes a status line for a press or an exit that the bar cannot show by itself.
    var onProblem: (String) -> Void = { _ in }

    /// Reads the script environment once, on the main thread at launch. `defaults` holds the switch and the
    /// approvals, and the Terminal fallback opens a script that the runner cannot start as its own process.
    init(defaults: any ScriptPreferences) {
        let store = UserDefaultsScriptApprovalStore(defaults: defaults)
        let inspector = ScriptFileInspector()
        let terminal = MainActor.assumeIsolated { TerminalFallback() }
        self.store = store
        self.inspector = inspector
        recorder = MainActor.assumeIsolated {
            ScriptApprovalRecorder(inspector: inspector, store: store)
        }
        guard let environment = ScriptEnvironmentBuilder.current() else {
            runner = nil
            return
        }
        runner = MainActor.assumeIsolated {
            ScriptRunner(
                inspector: inspector, approvals: store, spawner: PosixScriptSpawner(),
                environment: environment,
                runningMajor: ProcessInfo.processInfo.operatingSystemVersion.majorVersion,
                openInTerminal: { path in terminal.open(path: path) })
        }
        MainActor.assumeIsolated {
            terminal.onFailure = { [weak self] text in self?.onProblem(text) }
        }
    }

    /// The switch. Only the Advanced tab and the sheet's Turn On… change it, after the confirmation alert,
    /// so a config file can never turn it on.
    var isSwitchOn: Bool {
        store.scriptButtonsEnabled
    }

    /// Sets the switch and redraws the bar at once, so the script buttons wake or dim.
    func setSwitch(_ isOn: Bool) {
        guard store.scriptButtonsEnabled != isOn else { return }
        store.scriptButtonsEnabled = isOn
        onRedraw()
    }

    /// True while any run is held, which is when the bar shows the running line.
    var isAnyRunning: Bool {
        ledger.isAnyRunning
    }

    /// The state of the script at `path` as the bar draws it: `off` while the switch is off, so a
    /// script button never looks runnable then.
    func state(forPath path: String) -> ScriptState {
        let facts = inspector.drawFacts(atPath: path)
        return ScriptRule.state(
            path: path, facts: facts, approvals: store, enabled: store.scriptButtonsEnabled)
    }

    /// The state of the file at `path` with the switch ignored, which the button sheet shows. The bar and a
    /// press keep `off` first through `state` and `pressState`, so nothing is run or judged runnable while it is off.
    func fileState(forPath path: String) -> ScriptState {
        ScriptRule.fileState(path: path, facts: inspector.drawFacts(atPath: path), approvals: store)
    }

    /// The look of the script button `id` at `path` on the bar: whether it runs, the tooltip of why it does not, and
    /// whether its run is held.
    func look(id: String, path: String) -> ScriptButtonLook {
        ScriptButtonLook.make(
            state: state(forPath: path), environmentIsReady: runner != nil, isRunning: ledger.isRunning(id))
    }

    /// Starts the script of the button `id` titled `title`, at `path`, after its press. The press is claimed by the
    /// runner, which decides it in the background. A busy press answers at once and is silent.
    /// Each run is held under its own token, and its exit names its own button.
    func press(id: String, title: String, path: String) {
        guard let runner else {
            onProblem(ScriptButtonLook.unavailableTooltip)
            return
        }
        let token = UUID()
        MainActor.assumeIsolated {
            runner.run(
                id: id, path: path,
                onExit: { code in
                    Task { @MainActor in self.exited(id: id, token: token, title: title, code: code) }
                },
                completion: { outcome in
                    self.finished(outcome, id: id, token: token, title: title)
                })
        }
    }

    func approve(
        type: ButtonType, path: String, isStillWanted: @escaping @MainActor () -> Bool,
        completion: @escaping @MainActor (ScriptApproval?) -> Void
    ) {
        MainActor.assumeIsolated {
            recorder.approve(type: type, path: path, isStillWanted: isStillWanted) { [weak self] approval in
                if approval != nil {
                    self?.onRedraw()
                }
                completion(approval)
            }
        }
    }

    /// The outcome of a press, on the main actor. A started run holds its line, and the bar redraws or a status line is
    /// written as `ScriptPressReaction` says.
    private func finished(_ outcome: ScriptPressOutcome, id: String, token: UUID, title: String) {
        if outcome == .started {
            ledger.begin(id, token: token)
        }
        let effect = ScriptPressReaction.effect(for: outcome, title: title)
        if effect.redrawsBar {
            onRedraw()
        }
        if let problem = effect.problem {
            onProblem(problem)
        }
    }

    /// A run ended, on the main actor. Its line goes only while its own token is the one held, and its exit
    /// sentence names the button of its own press, whichever run holds the line now.
    private func exited(id: String, token: UUID, title: String, code: Int32) {
        if ledger.end(id, token: token) {
            onRedraw()
        }
        if let sentence = ScriptExitWords.sentence(title: title, exitCode: code) {
            onProblem(sentence)
        }
    }
}

/// The Terminal fallback of the runner. It opens the file in Terminal by its URL. A failure is reported to
/// the main actor as a status line that names the file, since the runner gives the path only.
@MainActor
private final class TerminalFallback {
    /// Receives the status line of a failure, on the main actor.
    var onFailure: (String) -> Void = { _ in }
    private let opener = TerminalScriptOpener(
        opener: WorkspaceScriptFileOpener(), terminalURL: WorkspaceScriptFileOpener.terminalURL)

    /// Opens `path` in Terminal, called on the main actor by the runner. A failure is reported on the main actor.
    func open(path: String) {
        let title = ButtonNames.scriptTitle(path)
        opener.open(path: path) { [weak self] _ in
            Task { @MainActor in
                self?.onFailure(ScriptPressReaction.terminalFailure(title: title))
            }
        }
    }
}
