import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Records, for each hash, whether it ran on the main thread. The hash may run on any thread, so the record is locked.
final class HashThreadLog: @unchecked Sendable {
    private let lock = NSLock()
    private var flags: [Bool] = []

    /// Records whether the calling thread is the main thread.
    func record() {
        lock.lock()
        defer { lock.unlock() }
        flags.append(Thread.isMainThread)
    }

    /// One entry per hash, true when that hash ran on the main thread.
    var mainThreadFlags: [Bool] {
        lock.lock()
        defer { lock.unlock() }
        return flags
    }
}

/// What a run's exit callback saw: whether the button's run was still active when the callback ran.
@MainActor
final class ExitSightings {
    private(set) var runWasActive: [Bool] = []

    /// Records one exit, with whether the run was still active at that moment.
    func record(runWasActive active: Bool) {
        runWasActive.append(active)
    }
}

/// A press reads the switch and the approval on the main actor, then hashes and decides the script on a background
/// thread, so a large or slow file cannot freeze the bar or Settings.
@Suite("A press decides the script on a background thread")
@MainActor
struct ScriptRunnerBackgroundTests {
    /// Input: an approved, runnable script pressed through an inspector whose hasher records its thread, with a fake
    /// spawner. Expected: exactly one hash runs, and it does not run on the main thread. Why: a hash on the main actor
    /// blocks the bar and Settings for as long as the read takes.
    @Test("the press hash runs on a background thread")
    func pressHashRunsOffTheMainThread() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let threads = HashThreadLog()
            let inspector = ScriptFileInspector(hasher: { @Sendable (handle: FileHandle) throws -> String in
                threads.record()
                return try ScriptFileInspector.sha256Hex(readingFrom: handle)
            })
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: FakeScriptSpawner(),
                inspector: inspector, terminal: TerminalRecorder())
            let outcome = await pressButton(runner, id: "deploy", path: script.path)
            #expect(outcome == .started)
            #expect(threads.mainThreadFlags == [false])
        }
    }

    /// Input: an approved script whose hash waits on a gate, pressed once, and pressed again while the first press is
    /// still being decided. Expected: the second press answers alreadyRunning at once, the spawner is not asked, and
    /// once the gate opens the first press starts the script once. Why: the id is claimed at the press, so a
    /// press made during the hash cannot start a second run or a second hash.
    @Test(
        "a second press while the first is still being decided answers alreadyRunning and starts nothing"
    )
    func secondPressWhileTheFirstIsBeingDecidedIsAnsweredAlreadyRunning() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let hashGate = DispatchSemaphore(value: 0)
            let inspector = ScriptFileInspector(hasher: { @Sendable (handle: FileHandle) throws -> String in
                // Bounded, so a failing test ends. The test opens the gate once the second press has been answered.
                _ = hashGate.wait(timeout: .now() + 30)
                return try ScriptFileInspector.sha256Hex(readingFrom: handle)
            })
            let spawner = FakeScriptSpawner()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, inspector: inspector,
                terminal: TerminalRecorder())
            let first = beginPress(runner, id: "deploy", path: script.path)
            let second = await pressButton(runner, id: "deploy", path: script.path)
            #expect(second == .alreadyRunning)
            #expect(spawner.requests.isEmpty)
            hashGate.signal()
            let firstOutcome = await first()
            #expect(firstOutcome == .started)
            #expect(spawner.requests.count == 1)
        }
    }

    /// Input: an approved script whose hash waits on a gate, pressed with the switch on, and then the switch is turned
    /// off on the main actor while that hash is still waiting. Expected: the press still starts, because the switch it
    /// was decided with was read at the press. Why: the switch is read from the store at the press, on the
    /// main actor, and the background decision never reads the store again.
    @Test(
        "the switch read at the press decides that press, even when the switch changes during the hash")
    func switchReadAtThePressDecidesThatPress() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let hashGate = DispatchSemaphore(value: 0)
            let inspector = ScriptFileInspector(hasher: { @Sendable (handle: FileHandle) throws -> String in
                _ = hashGate.wait(timeout: .now() + 30)
                return try ScriptFileInspector.sha256Hex(readingFrom: handle)
            })
            let spawner = FakeScriptSpawner()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, inspector: inspector,
                terminal: TerminalRecorder())
            let pending = beginPress(runner, id: "deploy", path: script.path)
            store.scriptButtonsEnabled = false
            hashGate.signal()
            let pendingOutcome = await pending()
            #expect(pendingOutcome == .started)
            #expect(spawner.requests.count == 1)
        }
    }

    /// Input: an approved script that starts through a fake spawner, which ends it with exit code 0 once the press has
    /// been reported. Its exit callback records whether the button's run was still active. Expected: the run is already
    /// freed when the exit code is reported. Why: a run leaves the running state before its exit code is reported, so
    /// a running line redrawn from the exit callback shows the button as free.
    @Test("a run is freed before its exit code is reported")
    func runIsFreedBeforeItsExitCodeIsReported() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let spawner = FakeScriptSpawner()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: TerminalRecorder()
            )
            let sightings = ExitSightings()
            let onExit: @Sendable (Int32) -> Void = { _ in
                MainActor.assumeIsolated {
                    sightings.record(runWasActive: runner.isRunning(id: "deploy"))
                }
            }
            let outcome = await pressButton(runner, id: "deploy", path: script.path, onExit: onExit)
            #expect(outcome == .started)
            spawner.finish(run: 0, code: 0)
            #expect(sightings.runWasActive == [false])
        }
    }

    /// Input: a fake spawner that fails its first start with a spawn error, then accepts a second press. Expected: the
    /// first press opens the file in Terminal and leaves the button free, and the second press starts the script.
    /// Why: a failed start frees its button, so a failure does not hold the button as running for good.
    @Test("after a failed spawn the button is free, and the next press starts")
    func failedSpawnFreesTheButton() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let spawner = FakeScriptSpawner()
            spawner.errorToThrow = .spawnFailed(EIO)
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let failed = await pressButton(runner, id: "deploy", path: script.path)
            try #require(
                failed == .openedInTerminal, "the failed start should open in Terminal, got \(failed)")
            #expect(runner.isRunning(id: "deploy") == false)
            spawner.errorToThrow = nil
            let again = await pressButton(runner, id: "deploy", path: script.path)
            #expect(again == .started)
            #expect(spawner.requests.count == 2)
        }
    }
}
