import Darwin
import Foundation
import Security
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The runner of an app command button. Each test names its input, what is expected and why. The fakes stand in for the
/// signing check, the spawn and the time limit, so no test waits for real time. Two real-process tests run a system
/// tool under a requirement pinned to that tool, and neither starts Herdr.
@Suite("An app command runs its command through the app's own tool")
@MainActor
struct AppCommandRunnerTests {
    /// The home folder of the fake runs. The fakes read nothing from it, so no folder is made for these tests.
    private let home = URL(fileURLWithPath: "/fixture/home", isDirectory: true)

    /// Herdr's designated requirement, the same text that the tool verifier's tests pin.
    private let herdrRequirement =
        "identifier \"dev.herdr.app\" and anchor apple generic and "
        + "certificate 1[field.1.2.840.113635.100.6.2.6] /* exists */ and "
        + "certificate leaf[field.1.2.840.113635.100.6.1.13] /* exists */ and "
        + "certificate leaf[subject.OU] = \"2W9652Q7QR\""

    /// Input: the split-right button at its shipped default key, and a check that returns a path of its own. Expected:
    /// the one spawned request runs the returned path with the arguments `do` and `pane.split:right`, the constant
    /// environment, and the home folder as its working folder. Why: the arguments come from the command table, and the
    /// child gets the same environment that a script child gets.
    @Test("the request carries the table's arguments and the constant environment")
    func requestCarriesTheTableArgumentsAndTheConstantEnvironment() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        _ = startPress(runner, try tableRoute("app.herdr.split-right"))
        _ = await armed.next()
        let request = try #require(spawner.requests.first)
        #expect(request.arguments == ["do", "pane.split:right"])
        #expect(request.environment == expectedBuiltVariables(home: home))
        #expect(request.workingDirectory == home.path)
    }

    /// Input: the same button, with a check that returns a path of its own. Expected: the spawned program is the
    /// returned path, and it is not the link that the table names. Why: the file that is checked is the file that runs,
    /// so a link repointed after the check cannot change what starts.
    @Test("the spawned program is the path the check returned, never the link")
    func spawnedProgramIsTheCheckedPath() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        _ = startPress(runner, try tableRoute("app.herdr.split-right"))
        _ = await armed.next()
        #expect(spawner.requests.first?.program == "/verified/herdr-real")
        #expect(spawner.requests.first?.program != "/fixture/home/.local/bin/herdr-app")
    }

    /// Input: the split-right button pressed with a check that passes. Expected: the check is asked once, about the
    /// tool in the home folder, under Herdr's designated requirement. Why: the tool that runs is the one the table
    /// names, and the pin is the one that Herdr's tool is signed with.
    @Test(
        "the check is asked once, about the tool in the home folder, under Herdr's designated requirement"
    )
    func checkIsAskedAboutTheToolInTheHomeFolder() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: FakeScriptSpawner(), timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        _ = startPress(runner, try tableRoute("app.herdr.split-right"))
        _ = await armed.next()
        let asked = try #require(verifier.recordedCalls.first)
        #expect(verifier.recordedCalls.count == 1)
        #expect(asked.link == "/fixture/home/.local/bin/herdr-app")
        #expect(asked.requirement == herdrRequirement)
    }

    /// Input: the split-right button, with a key that Herdr's keys file maps to pane.split:down, which is a command of
    /// the table. Expected: the arguments are `do` and `pane.split:down`. Why: a remap inside the command set changes
    /// what the button runs, so the run follows the key that the user chose.
    @Test("a key remapped inside the command set changes the arguments of the run")
    func remappedKeyInsideTheSetChangesTheArguments() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        _ = startPress(
            runner, try tableRoute("app.herdr.split-right"), key: .command("pane.split:down"))
        _ = await armed.next()
        #expect(spawner.requests.first?.arguments == ["do", "pane.split:down"])
    }

    /// Input: a key answer that names no command of the table: a key outside the command set, a key that is not a
    /// command, and a command that the table does not hold. Expected: each press is refused for its key, with no check
    /// and no spawn. Why: the arguments come only from the table and the closed command set, so no key answer can make
    /// the tool run anything else.
    @Test(
        "a key answer that names no command of the table is refused before any check or spawn",
        arguments: [HerdrKeyAnswer.outsideSet("agent.prev"), .notACommand, .command("window.close")])
    func keyWithoutACommandIsRefusedBeforeAnyCheck(key: HerdrKeyAnswer) async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        let route = try tableRoute("app.herdr.split-right")
        let record = startPress(runner, route, key: key)
        let outcome = try await record.firstOutcome()
        #expect(outcome == .refused(.keyNotACommand))
        #expect(verifier.recordedCalls.isEmpty)
        #expect(spawner.requests.isEmpty)
        #expect(timer.seconds.isEmpty)
        #expect(runner.isRunning(id: route.row.buttonID) == false)
    }

    /// Input: a check that fails or cannot run: a file that is unsigned, a file that cannot be read, and a requirement
    /// that cannot be read. Expected: each press is refused as a tool that did not verify, and nothing spawns. Why: a
    /// tool that does not pass its check never runs, and the refusal names the check.
    @Test(
        "a tool that fails or cannot be checked is refused and starts nothing",
        arguments: [
            AppToolVerificationError.failedCheck(errSecCSUnsigned), .unreadable, .invalidRequirement
        ])
    func toolThatCannotBeVerifiedIsRefused(error: AppToolVerificationError) async throws {
        let verifier = FakeToolVerifier(answer: .failure(error))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        let route = try tableRoute("app.herdr.split-right")
        let record = startPress(runner, route)
        let outcome = try await record.firstOutcome()
        #expect(outcome == .refused(.toolNotVerified))
        #expect(spawner.requests.isEmpty)
        #expect(timer.seconds.isEmpty)
        #expect(runner.isRunning(id: route.row.buttonID) == false)
    }

    /// Input: a press whose run has started, then a second press for the same button. Expected: the second press is
    /// ignored at once, and no second check or spawn happens. Why: a button runs one command at a time, and the second
    /// press is not counted.
    @Test("a second press while the first run is going is ignored and starts nothing")
    func secondPressWhileRunningIsIgnored() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        let route = try tableRoute("app.herdr.split-right")
        _ = startPress(runner, route)
        _ = await armed.next()
        let second = startPress(runner, route)
        let outcome = try await second.firstOutcome()
        #expect(outcome == .ignored)
        #expect(spawner.requests.count == 1)
        #expect(verifier.recordedCalls.count == 1)
        #expect(runner.isRunning(id: route.row.buttonID))
    }

    /// Input: a press whose check is still held at a gate by the test, then a second press for the same button.
    /// Expected: the second press is ignored, and nothing spawns until the check is released. Why: the button is
    /// claimed from the press until the run ends, so the check is covered too, and a press cannot slip past it.
    @Test("a second press while the first check is still running is ignored")
    func secondPressDuringTheCheckIsIgnored() async throws {
        let gate = DispatchSemaphore(value: 0)
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"), gate: gate)
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        let route = try tableRoute("app.herdr.split-right")
        let first = startPress(runner, route)
        let second = startPress(runner, route)
        let secondOutcome = try await second.firstOutcome()
        #expect(secondOutcome == .ignored)
        #expect(spawner.requests.isEmpty)
        gate.signal()
        _ = await armed.next()
        spawner.finish(run: 0, code: 0)
        let firstOutcome = try await first.firstOutcome()
        #expect(firstOutcome == .succeeded)
    }

    /// Input: a run whose child exits with status 0. Expected: the press reports success once the child has ended, and
    /// the button is free again when it reports. Why: status 0 is the only success, and the button must be usable after
    /// a run.
    @Test("a run that exits with status 0 reports success and frees its button")
    func runExitingWithZeroReportsSuccess() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        let route = try tableRoute("app.herdr.split-right")
        let record = startPress(runner, route)
        _ = await armed.next()
        spawner.finish(run: 0, code: 0)
        let outcome = try await record.firstOutcome()
        #expect(outcome == .succeeded)
        #expect(runner.isRunning(id: route.row.buttonID) == false)
    }

    /// Input: a run whose child exits with status 1. Expected: the press reports a failure that keeps that status. Why:
    /// a status other than 0 is a failure, and the status is kept so that the caller can say what failed.
    @Test("a run that exits with another status reports a failure with that status")
    func runExitingWithOtherStatusReportsFailure() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        let route = try tableRoute("app.herdr.split-right")
        let record = startPress(runner, route)
        _ = await armed.next()
        spawner.finish(run: 0, code: 1)
        let outcome = try await record.firstOutcome()
        #expect(outcome == .failed(exitStatus: 1))
        #expect(runner.isRunning(id: route.row.buttonID) == false)
    }

    /// Input: a press whose spawn throws. Expected: the press reports a failure with no status, no time limit is set,
    /// the button is free, and the spawn was tried once. Why: a child that never started has no status and no run to
    /// time, and a failed start is not retried, so one press never starts two children.
    @Test(
        "a spawn that throws reports a failure with no status, sets no time limit, and is not retried")
    func spawnThatThrowsReportsFailureWithoutRetry() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        spawner.errorToThrow = .spawnFailed(ENOENT)
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        let route = try tableRoute("app.herdr.split-right")
        let record = startPress(runner, route)
        let outcome = try await record.firstOutcome()
        #expect(outcome == .failed(exitStatus: nil))
        #expect(spawner.requests.count == 1)
        #expect(timer.seconds.isEmpty)
        #expect(runner.isRunning(id: route.row.buttonID) == false)
    }

    /// Input: the runner's default time limit. Expected: ten seconds. Why: a run that passes ten seconds is reported as
    /// failed and its button is freed, so the limit is part of what a user sees.
    @Test("the default time limit is ten seconds")
    func defaultTimeLimitIsTenSeconds() {
        #expect(AppCommandRunner.timeLimit == 10)
    }

    /// Input: a run that passes its time limit, which the test fires by hand. Expected: the press reports a failure
    /// with no status, the button is already free when that report is made, and the limit given was ten seconds. Why: a
    /// stuck tool must not hold its button, and the button is freed before the report, so a press made in reply finds
    /// it free.
    @Test("a run that passes the time limit reports a failure and frees its button before the report")
    func runPastTheTimeLimitFreesTheButtonFirst() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        let record = startPress(runner, try tableRoute("app.herdr.split-right"))
        _ = await armed.next()
        timer.fire(0)
        #expect(
            record.reports == [PressRecord.Report(outcome: .failed(exitStatus: nil), buttonWasFree: true)]
        )
        #expect(timer.seconds == [10])
    }

    /// Input: a run that passes its time limit, then a second press for the same button, then the first child ending
    /// late. Expected: the first press is reported once, the second run keeps the button, and the late exit changes
    /// nothing. Why: a late exit of an earlier run must not report a second time or free the button of a newer run.
    @Test(
        "a late exit after the time limit is not reported again and does not free a newer run's button")
    func lateExitAfterTheTimeLimitChangesNothing() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        let route = try tableRoute("app.herdr.split-right")
        let first = startPress(runner, route)
        _ = await armed.next()
        timer.fire(0)
        let second = startPress(runner, route)
        _ = await armed.next()
        spawner.finish(run: 0, code: 0)
        await flushMainQueue()
        #expect(first.reports.map(\.outcome) == [.failed(exitStatus: nil)])
        #expect(second.reports.isEmpty)
        #expect(runner.isRunning(id: route.row.buttonID))
    }

    /// Input: presses for two different Herdr buttons, one after the other. Expected: both start, each with its own
    /// spawn, in press order. Why: the claim is per button, so one button's run never holds another button back.
    @Test("a run for one button does not hold back a press for another button")
    func runForOneButtonDoesNotHoldAnother() async throws {
        let verifier = FakeToolVerifier(answer: .success("/verified/herdr-real"))
        let spawner = FakeScriptSpawner()
        let timer = ManualTimeLimit()
        let runner = makeAppRunner(verifier: verifier, spawner: spawner, timer: timer)
        var armed = timer.armed.makeAsyncIterator()
        _ = startPress(runner, try tableRoute("app.herdr.split-right"))
        _ = await armed.next()
        _ = startPress(runner, try tableRoute("app.herdr.split-down"))
        _ = await armed.next()
        #expect(
            spawner.requests.map(\.arguments) == [
                ["do", "pane.split:right"], ["do", "pane.split:down"]
            ])
    }

    /// Input: a real system tool, /bin/test, reached through a link in a scratch folder and run with the arguments `1
    /// -gt 2`. Its requirement pins the identifier com.apple.test under Apple's anchor. Expected: the child exits with
    /// the status its arguments give, 1, and the press reports exactly that. Why: this runs the real check of a link
    /// and the real disclaimed spawn end to end, with the arguments reaching the child in order, and it needs no Herdr.
    @Test(
        "a real system tool runs with its row's arguments and the press reports the status it exits with"
    )
    func realSystemToolReportsItsExitStatus() async throws {
        try await withScratchFolder { folder in
            let record = try startRealTestTool(in: folder, arguments: ["1", "-gt", "2"])
            let outcome = try await record.firstOutcome()
            #expect(outcome == .failed(exitStatus: 1))
        }
    }

    /// Input: the same real system tool with the arguments `2 -gt 1`. Expected: the child exits with status 0 and the
    /// press reports success. Why: the success path of a real child, with its status read from the process and not from
    /// a fake.
    @Test("a real system tool that exits with status 0 reports success")
    func realSystemToolReportsSuccess() async throws {
        try await withScratchFolder { folder in
            let record = try startRealTestTool(in: folder, arguments: ["2", "-gt", "1"])
            let outcome = try await record.firstOutcome()
            #expect(outcome == .succeeded)
        }
    }

    /// A runner whose check, spawn and time limit are the fakes given. The check uses the runner's own pin for each
    /// row.
    private func makeAppRunner(
        verifier: FakeToolVerifier, spawner: FakeScriptSpawner, timer: ManualTimeLimit
    ) -> AppCommandRunner {
        AppCommandRunner(
            verifier: verifier, spawner: spawner, environment: fixtureEnvironment(home: home),
            timeLimit: 10, scheduleTimeLimit: timer.schedule)
    }

    /// The route of a button of the command table, exactly as the table gives it.
    private func tableRoute(_ buttonID: String) throws -> AppCommandRoute {
        let row = try #require(AppCommandTable.rows.first { $0.buttonID == buttonID })
        return AppCommandRoute(row: row)
    }

    /// Presses the button of `route` on `runner` with `key`. Every outcome that the press reports is kept, with whether
    /// the button was free at the moment of the report.
    private func startPress(
        _ runner: AppCommandRunner, _ route: AppCommandRoute, key: HerdrKeyAnswer = .shippedDefault
    ) -> PressRecord {
        let record = PressRecord()
        let buttonID = route.row.buttonID
        runner.press(route, key: key) { outcome in
            record.record(outcome, buttonWasFree: !runner.isRunning(id: buttonID))
        }
        return record
    }

    /// Starts a press of a real system tool through the real check and the real spawner. The tool is /bin/test behind a
    /// link in `folder`, and its row gives `arguments`. The requirement pins the identifier com.apple.test under
    /// Apple's anchor.
    private func startRealTestTool(in folder: URL, arguments: [String]) throws -> PressRecord {
        let link = folder.appending(path: "tool").path
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: "/bin/test")
        let row = AppCommandRow(
            buttonID: "app.fixture.test", bundleID: "com.apple.test", toolPath: link,
            signingIdentifier: "com.apple.test", teamIdentifier: "", arguments: arguments,
            shippedKey: "cmd-]", offered: true)
        let runner = AppCommandRunner(
            verifier: AppToolVerifier(), spawner: PosixScriptSpawner(),
            environment: fixtureEnvironment(home: folder),
            requirement: { _ in "identifier \"com.apple.test\" and anchor apple" },
            timeLimit: 10, scheduleTimeLimit: ManualTimeLimit().schedule)
        return startPress(runner, AppCommandRoute(row: row))
    }
}

/// Stands in for the signing check. It records the link and the requirement of each call, and answers with the path or
/// the error it was given. A gate, when given, holds the answer until the test signals it; the wait is bounded so that
/// a failing test cannot hang. Checks run on background threads, so the record is locked.
private final class FakeToolVerifier: AppToolVerifying, @unchecked Sendable {
    private let lock = NSLock()
    private let answer: Result<String, AppToolVerificationError>
    private let gate: DispatchSemaphore?
    private var calls: [(link: String, requirement: String)] = []

    init(answer: Result<String, AppToolVerificationError>, gate: DispatchSemaphore? = nil) {
        self.answer = answer
        self.gate = gate
    }

    /// The calls made so far, in order.
    var recordedCalls: [(link: String, requirement: String)] {
        lock.lock()
        defer { lock.unlock() }
        return calls
    }

    func verifiedPath(for link: String, requirement: String) throws -> String {
        lock.lock()
        calls.append((link: link, requirement: requirement))
        lock.unlock()
        _ = gate?.wait(timeout: .now() + 30)
        return try answer.get()
    }
}

/// Stands in for the time limit of a run. It records each limit it is given and holds its action, which a test fires by
/// hand, so no test waits for real time. A limit whose run cancelled it does nothing when fired. `armed` yields once
/// for each limit that is set, so a test can wait until a run has started.
@MainActor
private final class ManualTimeLimit {
    /// One limit that was set: its action, and whether its run cancelled it.
    @MainActor
    private final class PendingLimit {
        let action: @MainActor @Sendable () -> Void
        var cancelled = false

        init(action: @escaping @MainActor @Sendable () -> Void) {
            self.action = action
        }
    }

    private var pending: [PendingLimit] = []
    private(set) var seconds: [TimeInterval] = []
    let armed: AsyncStream<Void>
    private let armedSignal: AsyncStream<Void>.Continuation

    init() {
        let made = AsyncStream.makeStream(of: Void.self)
        armed = made.stream
        armedSignal = made.continuation
    }

    /// Sets a limit of `seconds` whose action is `action`, and returns the call that cancels it.
    func schedule(
        after seconds: TimeInterval, _ action: @escaping @MainActor @Sendable () -> Void
    ) -> @MainActor () -> Void {
        let limit = PendingLimit(action: action)
        pending.append(limit)
        self.seconds.append(seconds)
        armedSignal.yield()
        return { limit.cancelled = true }
    }

    /// Fires the limit that was set as the `index`th, unless its run cancelled it first.
    func fire(_ index: Int) {
        let limit = pending[index]
        guard !limit.cancelled else { return }
        limit.action()
    }
}

/// The outcomes that one press reports. Each report is kept, so that a test can count them, and each is also yielded,
/// so that a test can wait for the first one.
@MainActor
private final class PressRecord {
    /// One report: the outcome, and whether the button was free when the report was made.
    struct Report: Equatable {
        let outcome: AppCommandOutcome
        let buttonWasFree: Bool
    }

    private(set) var reports: [Report] = []
    private let stream: AsyncStream<AppCommandOutcome>
    private let continuation: AsyncStream<AppCommandOutcome>.Continuation

    init() {
        let made = AsyncStream.makeStream(of: AppCommandOutcome.self)
        stream = made.stream
        continuation = made.continuation
    }

    /// Keeps one report, and yields its outcome.
    func record(_ outcome: AppCommandOutcome, buttonWasFree: Bool) {
        reports.append(Report(outcome: outcome, buttonWasFree: buttonWasFree))
        continuation.yield(outcome)
    }

    /// The first outcome that the press reports. It waits only until that report is made.
    func firstOutcome() async throws -> AppCommandOutcome {
        var iterator = stream.makeAsyncIterator()
        let outcome = await iterator.next()
        return try #require(outcome)
    }
}

/// Waits until the work that the main queue already holds has run. A callback from a background thread reaches the main
/// actor through that queue, so a test that has delivered such a callback waits here before it checks the result.
@MainActor
private func flushMainQueue() async {
    await withCheckedContinuation { continuation in
        DispatchQueue.main.async { continuation.resume() }
    }
}
