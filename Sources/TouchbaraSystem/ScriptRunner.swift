import Darwin
import Foundation
import TouchbaraCore

/// What a press on a script button did.
public enum ScriptPressOutcome: Equatable, Sendable {
    /// The rule refused the press for this state. Nothing started, and the bar redraws with the state's reason.
    case refused(ScriptState)
    /// The file could not be read for its hash, so nothing started.
    case unreadable
    /// The file has no #! line, so the system would start it only through a shell. Nothing started, and the file is
    /// never run through a shell or opened in Terminal.
    case refusedWithoutShell
    /// A run for this button is active, or a press for it is still being decided, so nothing new starts.
    case alreadyRunning
    /// The script runs as its own responsible process, and its exit code goes to the press's callback.
    case started
    /// The file opened in Terminal instead (fail closed). There is no running line and no exit code.
    case openedInTerminal
}

/// The environment a script child is given: seven variables, the home folder as its working folder, and
/// nothing from Touchbara's own environment.
public struct ScriptEnvironment: Equatable, Sendable {
    public let home: String
    public let userName: String
    public let shell: String
    public let language: String
    public let temporaryFolder: String
    public let pathEntries: [String]

    public init(
        home: String, userName: String, shell: String, language: String, temporaryFolder: String,
        pathEntries: [String]
    ) {
        self.home = home
        self.userName = userName
        self.shell = shell
        self.language = language
        self.temporaryFolder = temporaryFolder
        self.pathEntries = pathEntries
    }

    /// The variables the child is given: HOME, USER, LOGNAME, TMPDIR, LANG, SHELL and PATH. PATH is the path entries
    /// followed by the two Homebrew folders, so it is never empty.
    public var variables: [String: String] {
        [
            "HOME": home,
            "USER": userName,
            "LOGNAME": userName,
            "TMPDIR": temporaryFolder,
            "LANG": language,
            "SHELL": shell,
            "PATH": (pathEntries + ["/opt/homebrew/bin", "/usr/local/bin"]).joined(separator: ":")
        ]
    }
}

/// Runs a script button's file when a press asks. It is the only spawner of script files.
/// A press reads the switch and the approval on the main actor, where the store is. Its file is then hashed,
/// decided and started on one background thread, with no hop between those steps. A run ends on a
/// background thread, and its id is freed before its exit code is reported.
@MainActor
public final class ScriptRunner {
    /// The highest macOS major a recorded run passed. It is raised only by a new record. Above it, a
    /// script is never started directly (fail closed).
    public nonisolated static let provenMajor = 27

    private let inspector: ScriptFileInspector
    private let approvals: any ScriptApprovalStore
    private let spawner: any ScriptSpawner
    private let environment: ScriptEnvironment
    private let runningMajor: Int
    private let openInTerminal: (String) -> Void
    private let activeRuns = ActiveRuns()

    /// `runningMajor` is the macOS major this process runs on. `openInTerminal` opens a file in a visible Terminal
    /// window, the fallback when a file cannot be started as its own process. It is called on the main
    /// actor.
    public init(
        inspector: ScriptFileInspector, approvals: any ScriptApprovalStore, spawner: any ScriptSpawner,
        environment: ScriptEnvironment, runningMajor: Int, openInTerminal: @escaping (String) -> Void
    ) {
        self.inspector = inspector
        self.approvals = approvals
        self.spawner = spawner
        self.environment = environment
        self.runningMajor = runningMajor
        self.openInTerminal = openInTerminal
    }

    /// Handles a press on the button `id`, whose script is at `path`. The id is claimed at once, so a second press for
    /// it answers alreadyRunning while the first is still being decided. The switch and the approval are
    /// copied from the store here, at the press. The file is then hashed and `ScriptRule.pressState`
    /// decides it, on a background thread. `completion` is called once, on the main actor, with the
    /// outcome, and the id is freed before it on every path that starts nothing. `onExit` is called once, from a
    /// background thread, after the run has been freed, and never before `completion` returns.
    public func run(
        id: String, path: String, onExit: @escaping @Sendable (Int32) -> Void,
        completion: @escaping @MainActor @Sendable (ScriptPressOutcome) -> Void
    ) {
        guard activeRuns.claim(id) else {
            completion(.alreadyRunning)
            return
        }
        let job = PressJob(
            id: id, path: path, approvals: PressApprovals(store: approvals, path: path),
            inspector: inspector, spawner: spawner, environment: environment,
            runningMajor: runningMajor, runs: activeRuns, onExit: onExit)
        DispatchQueue.global(qos: .userInitiated).async(
            execute: Self.backgroundWork(job, runner: self, completion: completion))
    }

    /// Builds the background block of one press. It is made in a nonisolated function on purpose: a block made in a
    /// main-actor context is main-actor isolated, so the background queue would trap when it runs it. The block holds
    /// the job, which is not Sendable, so it is a work item, which takes a block that is not checked for Sendable.
    nonisolated private static func backgroundWork(
        _ job: PressJob, runner: ScriptRunner,
        completion: @escaping @MainActor @Sendable (ScriptPressOutcome) -> Void
    ) -> DispatchWorkItem {
        let id = job.id
        return DispatchWorkItem(qos: .userInitiated) {
            let decision = decide(job)
            Task { @MainActor in runner.report(decision, id: id, completion: completion) }
        }
    }

    /// True while a press or a run for `id` is active.
    public func isRunning(id: String) -> Bool {
        activeRuns.contains(id)
    }

    /// Carries out a background decision on the main actor. A path that starts nothing frees the id, then reports the
    /// outcome. A Terminal fallback opens its file, frees the id, then reports. A started run keeps its id until its
    /// exit, and its exit is held back until this report has returned. The main actor is serial, so no press can come
    /// between the free and the report.
    private func report(
        _ decision: PressDecision, id: String, completion: @MainActor @Sendable (ScriptPressOutcome) -> Void
    ) {
        switch decision {
        case .nothingStarted(let outcome):
            activeRuns.end(id)
            completion(outcome)
        case .openInTerminal(let program):
            openInTerminal(program)
            activeRuns.end(id)
            completion(.openedInTerminal)
        case .started(let started):
            completion(.started)
            started.signal()
        }
    }

    /// Hashes the file, decides it with the rule and the copies taken at the press, and starts it when the rule allows.
    nonisolated private static func decide(_ job: PressJob) -> PressDecision {
        let facts: ScriptFileFacts
        do {
            facts = try job.inspector.pressFacts(atPath: job.path)
        } catch {
            return .nothingStarted(.unreadable)
        }
        let state = ScriptRule.pressState(
            path: job.path, facts: facts, approvals: job.approvals,
            enabled: job.approvals.scriptButtonsEnabled)
        // The claim made at the press is this press's own, so no other run is counted here.
        guard ScriptRule.canStart(state, runIsActive: false) else {
            return .nothingStarted(.refused(state))
        }
        // A runnable file exists, so its path leads somewhere. A nil path is refused as missing, never guessed.
        guard let program = facts.resolvedPath else {
            return .nothingStarted(.refused(.missing))
        }
        return start(job, ResolvedScript(program: program, firstLine: facts.firstLine))
    }

    /// Starts the resolved file as its own process, opens it in Terminal, or refuses it (fail closed).
    /// It starts the file that was hashed, with no shell and no arguments.
    nonisolated private static func start(_ job: PressJob, _ script: ResolvedScript) -> PressDecision {
        guard job.runningMajor <= Self.provenMajor else {
            return terminalFallback(script)
        }
        let started = DispatchSemaphore(value: 0)
        let request = ScriptSpawnRequest(
            program: script.program, environment: job.environment.variables,
            workingDirectory: job.environment.home)
        let onChildExit = exitHandler(id: job.id, runs: job.runs, started: started, onExit: job.onExit)
        do {
            try job.spawner.spawn(request, onExit: onChildExit)
            return .started(started)
        } catch ScriptSpawnError.spawnFailed(ENOEXEC) {
            return .nothingStarted(.refusedWithoutShell)
        } catch {
            return terminalFallback(script)
        }
    }

    /// The Terminal fallback. A file with no #! line is refused instead, since Terminal's shell would
    /// run it as shell text. A first line that cannot be read is refused too (fail closed).
    nonisolated private static func terminalFallback(_ script: ResolvedScript) -> PressDecision {
        guard let line = script.firstLine, line.hasPrefix("#!") else {
            return .nothingStarted(.refusedWithoutShell)
        }
        return .openInTerminal(script.program)
    }

    /// The handler the spawn calls from its background thread. It waits until the start has been reported, so the exit
    /// never overtakes the start. It then frees the button's run, and only then reports the code.
    nonisolated private static func exitHandler(
        id: String, runs: ActiveRuns, started: DispatchSemaphore,
        onExit: @escaping @Sendable (Int32) -> Void
    ) -> @Sendable (Int32) -> Void {
        { code in
            started.wait()
            runs.end(id)
            onExit(code)
        }
    }
}

/// The file a press has hashed and resolved: the path that starts, and the first line that the #! check reads.
private struct ResolvedScript {
    let program: String
    let firstLine: String?
}

/// What one press hands to its background block: the copies taken at the press, and the objects the decision needs.
private struct PressJob {
    let id: String
    let path: String
    let approvals: PressApprovals
    let inspector: ScriptFileInspector
    let spawner: any ScriptSpawner
    let environment: ScriptEnvironment
    let runningMajor: Int
    let runs: ActiveRuns
    let onExit: @Sendable (Int32) -> Void
}

/// What the background block decided for one press. The main actor carries the decision out.
private enum PressDecision: Sendable {
    /// Nothing started. The report frees the id, then reports this outcome as it is.
    case nothingStarted(ScriptPressOutcome)
    /// The file opens in Terminal. The report opens it, frees the id, then reports openedInTerminal.
    case openInTerminal(String)
    /// The child started. The semaphore is signalled once the start has been reported, which releases the exit.
    case started(DispatchSemaphore)
}

/// The switch and the approval for one path, copied from the store on the main actor at the press. The
/// background decision reads only this copy, so the store is never touched off the main actor.
private final class PressApprovals: ScriptApprovalStore, Sendable {
    private let switchIsOn: Bool
    private let path: String
    private let approval: ScriptApproval?

    init(store: any ScriptApprovalStore, path: String) {
        switchIsOn = store.scriptButtonsEnabled
        self.path = path
        approval = store.approval(forPath: path)
    }

    var scriptButtonsEnabled: Bool {
        get { switchIsOn }
        set(proposed) {
            preconditionFailure("a press's copy of the switch is read only, not set to \(proposed)")
        }
    }

    func approval(forPath path: String) -> ScriptApproval? {
        path == self.path ? approval : nil
    }

    func setApproval(_ approval: ScriptApproval?, forPath path: String) {
        preconditionFailure("a press's copy of the approvals is read only")
    }
}
