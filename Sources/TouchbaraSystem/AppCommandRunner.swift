import Foundation
import TouchbaraCore
import os

/// What a press of an app command button ended with. A press that starts a run reports once, when the run ends.
public enum AppCommandOutcome: Equatable, Sendable {
    /// A run of this button is still going, so this press starts nothing and is not counted.
    case ignored
    /// The press starts nothing, for the reason given.
    case refused(AppCommandRunRefusal)
    /// The tool exited with status 0.
    case succeeded
    /// The run failed. `exitStatus` is the status the tool exited with, or nil when the tool could not be started or
    /// ran past the time limit.
    case failed(exitStatus: Int32?)
}

/// Why the runner refuses a press. A refused press starts nothing.
public enum AppCommandRunRefusal: Equatable, Sendable {
    /// The tool at the button's path did not pass its check, or could not be checked.
    case toolNotVerified
    /// The key answer names no command of the command table, so there is no command to give the tool.
    case keyNotACommand
}

/// Calls `action` once on the main actor after `seconds`, unless the returned call is made first. The live scheduler
/// uses the main queue, and a test passes one that fires on demand.
public typealias TimeLimitScheduler =
    @MainActor (
        _ seconds: TimeInterval, _ action: @escaping @MainActor @Sendable () -> Void
    ) -> @MainActor () -> Void

/// Runs an app command button's command through the app's own command tool: as its own responsible process, with no
/// shell, no Terminal, and only the arguments that the command table and the key answer give. Every press checks the
/// tool first, then starts the file that the check returned, never the link. The button is claimed from the press until
/// its run ends or passes the time limit. Only the button's id and the exit status are logged.
@MainActor
public final class AppCommandRunner {
    /// How long a run may take before its button is freed. The child is not killed, so it keeps running.
    nonisolated public static let timeLimit: TimeInterval = 10

    /// The live time limit: a work item on the main queue.
    nonisolated public static let dispatchTimeLimit: TimeLimitScheduler = { seconds, action in
        let work = DispatchWorkItem { MainActor.assumeIsolated { action() } }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
        return { work.cancel() }
    }

    /// The requirement that a row's tool must satisfy: the row's own signing identifier and team.
    nonisolated public static func pinnedRequirement(for row: AppCommandRow) -> String {
        AppToolVerifier.requirement(identifier: row.signingIdentifier, team: row.teamIdentifier)
    }

    private let verifier: any AppToolVerifying
    private let spawner: any ScriptSpawner
    private let environment: ScriptEnvironment
    private let requirement: @Sendable (AppCommandRow) -> String
    private let timeLimit: TimeInterval
    private let scheduleTimeLimit: TimeLimitScheduler
    private let activeRuns = ActiveRuns()

    /// The runner. `requirement` gives the pin that each row's tool must satisfy, and defaults to the row's own pin.
    /// `timeLimit` and `scheduleTimeLimit` set how long a run may take and how that time is counted.
    public init(
        verifier: any AppToolVerifying, spawner: any ScriptSpawner, environment: ScriptEnvironment,
        requirement: @escaping @Sendable (AppCommandRow) -> String = {
            AppCommandRunner.pinnedRequirement(for: $0)
        },
        timeLimit: TimeInterval = AppCommandRunner.timeLimit,
        scheduleTimeLimit: @escaping TimeLimitScheduler = AppCommandRunner.dispatchTimeLimit
    ) {
        self.verifier = verifier
        self.spawner = spawner
        self.environment = environment
        self.requirement = requirement
        self.timeLimit = timeLimit
        self.scheduleTimeLimit = scheduleTimeLimit
    }

    /// True while a press or a run for the button `id` is active.
    public func isRunning(id: String) -> Bool {
        activeRuns.contains(id)
    }

    /// Presses the button of `route`, with the answer that its key gave at this press. `finish` is called once, on the
    /// main actor, with the outcome: at once when the press is ignored or refused for its key, and later when a started
    /// run ends.
    public func press(
        _ route: AppCommandRoute, key: HerdrKeyAnswer,
        finish: @escaping @MainActor @Sendable (AppCommandOutcome) -> Void
    ) {
        let row = route.row
        guard activeRuns.claim(row.buttonID) else {
            finish(.ignored)
            return
        }
        guard let arguments = Self.arguments(for: row, key: key) else {
            activeRuns.end(row.buttonID)
            finish(.refused(.keyNotACommand))
            return
        }
        let run = AppCommandRun(
            id: row.buttonID, activeRuns: activeRuns, timeLimit: timeLimit,
            scheduleTimeLimit: scheduleTimeLimit, finish: finish)
        let job = StartJob(
            link: row.expandedToolPath(home: environment.home), requirement: requirement(row),
            arguments: arguments, environment: environment, verifier: verifier, spawner: spawner, run: run
        )
        DispatchQueue.global(qos: .userInitiated).async(execute: Self.backgroundWork(job))
    }

    /// The arguments that the tool is given: `do` and the command the key answer names, or the row's own arguments when
    /// the key is at its shipped default. Nil when the answer names no command that the table holds for this app, so
    /// nothing starts.
    nonisolated static func arguments(for row: AppCommandRow, key: HerdrKeyAnswer) -> [String]? {
        switch key {
        case .shippedDefault:
            return row.arguments
        case .command(let command):
            let held = AppCommandTable.rows.contains { other in
                other.bundleID == row.bundleID && other.arguments == ["do", command]
            }
            return held ? ["do", command] : nil
        case .outsideSet, .notACommand:
            return nil
        }
    }

    /// Builds the background work item of one press. It is made in a nonisolated function, because a block made in a
    /// main-actor context is main-actor isolated, and the background queue would trap when it runs it. The work item
    /// takes a block that is not checked for Sendable, which lets the job, which is not Sendable, be carried into it.
    nonisolated private static func backgroundWork(_ job: StartJob) -> DispatchWorkItem {
        DispatchWorkItem(qos: .userInitiated) {
            startInBackground(job)
        }
    }

    /// Checks the tool, then starts the file that the check returned. A failed check, or a spawn that throws, is
    /// reported on the main actor. The time limit is set only once the child exists, so it cannot expire before the
    /// child starts.
    nonisolated private static func startInBackground(_ job: StartJob) {
        let run = job.run
        let program: String
        do {
            program = try job.verifier.verifiedPath(for: job.link, requirement: job.requirement)
        } catch {
            Task { @MainActor in run.settle(.refused(.toolNotVerified)) }
            return
        }
        let request = ScriptSpawnRequest(
            program: program, environment: job.environment.variables,
            workingDirectory: job.environment.home, arguments: job.arguments)
        let onExit: @Sendable (Int32) -> Void = { code in
            Task { @MainActor in run.exited(code) }
        }
        do {
            try job.spawner.spawn(request, onExit: onExit)
        } catch {
            Task { @MainActor in run.settle(.failed(exitStatus: nil)) }
            return
        }
        Task { @MainActor in run.started() }
    }
}

/// What one press hands to its background work: the values taken at the press, and the run that it reports to.
private struct StartJob {
    let link: String
    let requirement: String
    let arguments: [String]
    let environment: ScriptEnvironment
    let verifier: any AppToolVerifying
    let spawner: any ScriptSpawner
    let run: AppCommandRun
}

/// One press that claimed its button, on the main actor. The check and the spawn report to it from the background,
/// and the child's exit reports to it from a thread of its own. The first report that ends the run sets its outcome,
/// and any later report changes nothing, so a late exit can neither report twice nor free a newer run's button.
@MainActor
private final class AppCommandRun {
    /// Where the run stands: claimed while the check and the spawn go on, running once the child exists, and ended.
    private enum Phase {
        case starting
        case running
        case ended
    }

    private let id: String
    private let activeRuns: ActiveRuns
    private let timeLimit: TimeInterval
    private let scheduleTimeLimit: TimeLimitScheduler
    private let finish: @MainActor @Sendable (AppCommandOutcome) -> Void
    private let logger = Logger(subsystem: "dev.touchbara.app", category: "app commands")
    private var phase = Phase.starting
    private var cancelTimeLimit: (@MainActor () -> Void)?

    init(
        id: String, activeRuns: ActiveRuns, timeLimit: TimeInterval,
        scheduleTimeLimit: @escaping TimeLimitScheduler,
        finish: @escaping @MainActor @Sendable (AppCommandOutcome) -> Void
    ) {
        self.id = id
        self.activeRuns = activeRuns
        self.timeLimit = timeLimit
        self.scheduleTimeLimit = scheduleTimeLimit
        self.finish = finish
    }

    /// The child exists, so its time limit starts now. A run that has already ended starts no limit.
    func started() {
        guard phase == .starting else { return }
        phase = .running
        cancelTimeLimit = scheduleTimeLimit(timeLimit) { [weak self] in
            self?.settle(.failed(exitStatus: nil))
        }
    }

    /// The child ended with `status`. Status 0 is a success, and any other status is a failure that keeps the status.
    func exited(_ status: Int32) {
        settle(status == 0 ? .succeeded : .failed(exitStatus: status))
    }

    /// Ends the run with `outcome`, unless it has ended already. The button is freed before the outcome is reported, so
    /// a press made in reply to the report finds the button free.
    func settle(_ outcome: AppCommandOutcome) {
        guard phase != .ended else { return }
        phase = .ended
        cancelTimeLimit?()
        cancelTimeLimit = nil
        activeRuns.end(id)
        logger.notice(
            "app command \(self.id, privacy: .public) ended: \(Self.summary(of: outcome), privacy: .public)"
        )
        finish(outcome)
    }

    /// The words that the log gives an outcome: the exit status, or why there is none. The log never names the command.
    private static func summary(of outcome: AppCommandOutcome) -> String {
        switch outcome {
        case .ignored:
            return "ignored"
        case .refused:
            return "refused"
        case .succeeded:
            return "exit status 0"
        case .failed(let status?):
            return "exit status \(status)"
        case .failed(nil):
            return "no exit status"
        }
    }
}
