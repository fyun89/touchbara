import Darwin
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A script starts directly only when the disclaimed spawn is proven: the disclaim call works, and the running macOS
/// is the proven major or older. Otherwise the file is opened in Terminal, or refused. These tests use a fake
/// spawner, so no child process starts and no Terminal window opens.
@Suite("Fail closed: a script starts directly only when the disclaimed spawn is proven")
@MainActor
struct ScriptRunnerFailClosedTests {
    /// Input: a runnable script, and a spawner that reports the disclaim symbol missing. Expected: the press answers
    /// openedInTerminal, the Terminal opener is given the file's path, and no child is started. Why: without the
    /// disclaim call the script would share Touchbara's Accessibility permission, so it is opened in
    /// Terminal instead.
    @Test("a missing disclaim symbol opens the file in Terminal and starts no child")
    func missingDisclaimSymbolOpensInTerminal() async throws {
        try await withScratchFolder { folder in
            let store = makeStore(enabled: true)
            let script = try approvedDeployScript(in: folder, store: store)
            let spawner = FakeScriptSpawner()
            spawner.errorToThrow = .disclaimUnavailable
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            try #require(outcome == .openedInTerminal, "the file should open in Terminal, got \(outcome)")
            #expect(terminal.openedPaths == [script.path])
            #expect(spawner.startedCount == 0)
        }
    }

    /// Input: a runnable script, and a spawner whose disclaim call returns 22. Expected: the press answers
    /// openedInTerminal, the Terminal opener is given the file's path, and no child is started. Why: a disclaim call
    /// that fails leaves the child unprotected, so the file is opened in Terminal instead (fail closed).
    @Test("a failing disclaim call opens the file in Terminal and starts no child")
    func failingDisclaimCallOpensInTerminal() async throws {
        try await withScratchFolder { folder in
            let store = makeStore(enabled: true)
            let script = try approvedDeployScript(in: folder, store: store)
            let spawner = FakeScriptSpawner()
            spawner.errorToThrow = .disclaimFailed(22)
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            try #require(outcome == .openedInTerminal, "the file should open in Terminal, got \(outcome)")
            #expect(terminal.openedPaths == [script.path])
            #expect(spawner.startedCount == 0)
        }
    }

    /// Input: a runnable script, and a spawner whose start fails with ENOENT. Expected: the press answers
    /// openedInTerminal, the file is opened in Terminal once, and the spawner saw exactly one attempt. Why: a failed
    /// start is not retried as a plain spawn, which would run the file without the disclaim (fail closed).
    @Test("a failed spawn opens the file in Terminal after one attempt, with no direct retry")
    func failedSpawnOpensInTerminalWithoutARetry() async throws {
        try await withScratchFolder { folder in
            let store = makeStore(enabled: true)
            let script = try approvedDeployScript(in: folder, store: store)
            let spawner = FakeScriptSpawner()
            spawner.errorToThrow = .spawnFailed(ENOENT)
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            try #require(outcome == .openedInTerminal, "the file should open in Terminal, got \(outcome)")
            #expect(terminal.openedPaths == [script.path])
            #expect(spawner.requests.count == 1, "the spawner should see one attempt, not a retry")
            #expect(spawner.startedCount == 0)
        }
    }

    /// Input: a runnable script, and a runner on a macOS one major above the proven major. Expected: the press
    /// answers openedInTerminal, the spawner is never asked to start anything, and the file is opened in Terminal.
    /// Why: the disclaimed spawn is proven only on the recorded major, so a newer system never starts a script
    /// directly (fail closed).
    @Test("a major above the proven one opens the file in Terminal without spawning")
    func majorAboveTheProvenOneOpensInTerminalWithoutSpawning() async throws {
        try await withScratchFolder { folder in
            let store = makeStore(enabled: true)
            let script = try approvedDeployScript(in: folder, store: store)
            let spawner = FakeScriptSpawner()
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner,
                runningMajor: ScriptRunner.provenMajor + 1, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            try #require(outcome == .openedInTerminal, "the file should open in Terminal, got \(outcome)")
            #expect(spawner.requests.isEmpty, "a newer macOS must never be asked to spawn directly")
            #expect(terminal.openedPaths == [script.path])
        }
    }

    /// Input: a runnable script, and a runner on macOS 27, the proven major. Expected: the press answers
    /// started, the spawner receives one request for the script's own path, with the built environment and the home
    /// folder as the working folder, and nothing opens in Terminal. Why: on the proven major the disclaimed spawn is
    /// trusted, so the script runs directly.
    @Test("on the proven major the script starts directly with the built environment")
    func provenMajorStartsDirectlyWithTheBuiltEnvironment() async throws {
        try await withScratchFolder { folder in
            let home = try makeHome(in: folder)
            let store = makeStore(enabled: true)
            let script = try approvedDeployScript(in: folder, store: store)
            let spawner = FakeScriptSpawner()
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: home, spawner: spawner, runningMajor: 27, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            try #require(outcome == .started, "macOS 27 should start the script directly, got \(outcome)")
            #expect(spawner.requests == [spawnRequest(program: script.path, home: home)])
            #expect(terminal.openedPaths.isEmpty)
        }
    }

    /// Input: a runnable script with a #! line, and a spawner that reports ENOEXEC for it, which is what the system
    /// reports for a file it cannot start without a shell. Expected: the press answers refusedWithoutShell, the
    /// Terminal opener is never called, and the only attempt is the file itself. Why: a direct ENOEXEC is
    /// refused, never opened in Terminal, because Terminal would run the file through the user's shell.
    @Test("a file the system cannot start without a shell is refused and never sent to Terminal")
    func fileWithoutAShebangIsRefusedAndNeverSentToTerminal() async throws {
        try await withScratchFolder { folder in
            let store = makeStore(enabled: true)
            let script = try approvedDeployScript(in: folder, store: store)
            let spawner = FakeScriptSpawner()
            spawner.errorToThrow = .spawnFailed(ENOEXEC)
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .refusedWithoutShell)
            #expect(terminal.openedPaths.isEmpty)
            #expect(spawner.requests.map(\.program) == [script.path])
            #expect(spawner.startedCount == 0)
        }
    }

    /// Input: a link named deploy.sh to a runnable script, approved through the link. The spawner moves the link to
    /// another script between the hash and the start. Expected: the press answers started, and the spawner is asked to
    /// run the file that was hashed, which is the link's target before the move. Why: a link changed after
    /// the hash must never run a file that was not checked.
    @Test("the file that was hashed is the file that starts, even when the link moves")
    func startedFileIsTheResolvedPathThatWasHashed() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let target = try writeScript(
                markerScript(writing: "target", to: marker), named: "target.sh", in: folder)
            let other = try writeScript(
                markerScript(writing: "other", to: marker), named: "other.sh", in: folder)
            let link = folder.appending(path: "deploy.sh")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
            let store = makeStore(enabled: true)
            try approve(link, in: store)
            let spawner = FakeScriptSpawner()
            spawner.beforeStart = {
                do {
                    try FileManager.default.removeItem(at: link)
                    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: other)
                } catch {
                    Issue.record("the test could not move the link: \(error)")
                }
            }
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: link.path) { _ in }
            try #require(outcome == .started, "the link's target should start, got \(outcome)")
            #expect(spawner.requests.map(\.program) == [target.path])
            #expect(terminal.openedPaths.isEmpty)
        }
    }

    /// Input: two runnable scripts, A and B. A is pressed, pressed again while it runs, then B is pressed. A then
    /// ends and is pressed once more. Expected: the second press of A answers alreadyRunning and starts nothing, B
    /// starts, and after A ends its button starts again. Why: one run per button at a time, and a run that
    /// has ended frees its button before its exit code is reported, so the check after the exit is exact.
    @Test("a second press of a running button starts nothing, and a finished run frees its button")
    func secondPressOfARunningButtonIsIgnored() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let first = try approvedScript(named: "a.sh", writing: "a", to: marker, in: folder, store: store)
            let second = try approvedScript(named: "b.sh", writing: "b", to: marker, in: folder, store: store)
            let spawner = FakeScriptSpawner()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: TerminalRecorder())
            let started = await pressButton(runner, id: "a", path: first.path) { _ in }
            try #require(started == .started, "the first press should start, got \(started)")
            #expect(runner.isRunning(id: "a"))
            let repeated = await pressButton(runner, id: "a", path: first.path) { _ in }
            #expect(repeated == .alreadyRunning)
            #expect(spawner.requests.count == 1, "a repeated press must not reach the spawner")
            let other = await pressButton(runner, id: "b", path: second.path) { _ in }
            #expect(other == .started)
            #expect(spawner.requests.count == 2)
            spawner.finish(run: 0, code: 0)
            #expect(runner.isRunning(id: "a") == false)
            let again = await pressButton(runner, id: "a", path: first.path) { _ in }
            #expect(again == .started)
        }
    }

    /// Input: an approved executable file with no #! line, and a runner on macOS one major above the proven major, with
    /// a spawner that would start whatever it is asked to. Expected: the press answers refusedWithoutShell, the
    /// Terminal opener is never called, the spawner is never asked, and no marker is written. Why:
    /// Terminal would run the file through the user's shell, which a press never does, so a file with no
    /// #! line is refused on the Terminal path too.
    @Test("a file without a #! line is refused, never sent to Terminal, above the proven major")
    func fileWithoutAShebangIsRefusedAboveTheProvenMajor() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let script = try writeScript("echo ran >> '\(marker.path)'\n", named: "deploy.sh", in: folder)
            let store = makeStore(enabled: true)
            try approve(script, in: store)
            let spawner = FakeScriptSpawner()
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner,
                runningMajor: ScriptRunner.provenMajor + 1, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .refusedWithoutShell)
            #expect(terminal.openedPaths.isEmpty)
            #expect(spawner.requests.isEmpty)
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
        }
    }

    /// Input: an approved executable file with no #! line, pressed on the proven major, with a spawner whose disclaim
    /// call is unavailable. Expected: the press answers refusedWithoutShell, the Terminal opener is never called, and
    /// no marker is written. Why: the Terminal fallback would run the file through the user's shell, so a file
    /// with no #! line is refused instead of being opened there.
    @Test("a file without a #! line is refused, never sent to Terminal, when the disclaim is unavailable")
    func fileWithoutAShebangIsRefusedWhenTheDisclaimIsUnavailable() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let script = try writeScript("echo ran >> '\(marker.path)'\n", named: "deploy.sh", in: folder)
            let store = makeStore(enabled: true)
            try approve(script, in: store)
            let spawner = FakeScriptSpawner()
            spawner.errorToThrow = .disclaimUnavailable
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .refusedWithoutShell)
            #expect(terminal.openedPaths.isEmpty)
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
        }
    }

    /// Input: an approved executable file with no #! line, pressed on the proven major, with a spawner that starts it.
    /// Expected: the spawner is asked to start the file itself, and the press answers started. Why: the
    /// refusal of a file with no #! line reaches only the Terminal fallbacks. On the proven major the direct
    /// spawn stays, and the kernel decides, as it does for a binary.
    @Test(
        "on the proven major a file without a #! line still goes to the spawner, which lets the kernel decide"
    )
    func fileWithoutAShebangIsSpawnedDirectlyOnTheProvenMajor() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let script = try writeScript("echo ran >> '\(marker.path)'\n", named: "deploy.sh", in: folder)
            let store = makeStore(enabled: true)
            try approve(script, in: store)
            let spawner = FakeScriptSpawner()
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .started)
            #expect(spawner.requests.map(\.program) == [script.path])
            #expect(terminal.openedPaths.isEmpty)
        }
    }
}

/// The setup most of these tests share: a runnable script named deploy.sh in `folder`, approved in `store`.
private func approvedDeployScript(in folder: URL, store: any ScriptApprovalStore) throws -> URL {
    try approvedScript(
        named: "deploy.sh", writing: "ran", to: folder.appending(path: "marker.txt"), in: folder, store: store
    )
}
