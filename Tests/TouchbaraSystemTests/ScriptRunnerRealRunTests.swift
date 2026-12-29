import Darwin
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A press on a script button runs the file as its own process: no arguments, no shell, the built environment, the
/// home folder as the working folder, and only stdin, stdout and stderr open, on /dev/null.
/// These tests run real temporary scripts through the real spawner.
@Suite("A press runs the script as its own process")
@MainActor
struct ScriptRunnerRealRunTests {
    /// Input: an approved, executable script that appends "ran" to a marker file, pressed once. Expected: the press
    /// starts the run, the child ends with exit code 0, and the marker holds "ran" with no Terminal window opened.
    /// Why: a runnable button has to run its script at all, and a run that starts must leave its evidence on disk.
    @Test("a runnable script starts and writes its marker")
    func runsTheScriptAndWritesItsMarker() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let terminal = TerminalRecorder()
            let runner = makeRunner(store: store, home: try makeHome(in: folder), terminal: terminal)
            let exits = ExitRecorder()
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { exits.record($0) }
            try #require(outcome == .started, "a runnable script should start, got \(outcome)")
            #expect(exits.awaitExit() == 0)
            let written = try String(contentsOf: marker, encoding: .utf8)
            #expect(written == "ran\n")
            #expect(terminal.openedPaths.isEmpty)
        }
    }

    /// Input: an approved script that appends "ran" to the marker and then exits with status 2. Expected: the press
    /// starts the run, and the run reports exit code 2. Why: a failing script must be told apart from one that
    /// succeeded, so the status line can name the code.
    @Test("a script that exits with status 2 reports 2")
    func reportsTheExitCodeOfAScriptThatExitsWithTwo() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try writeScript(
                markerScript(writing: "ran", to: marker, exitingWith: 2), named: "fail.sh", in: folder)
            try approve(script, in: store)
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), terminal: TerminalRecorder())
            let exits = ExitRecorder()
            let outcome = await pressButton(runner, id: "fail", path: script.path) { exits.record($0) }
            try #require(outcome == .started, "a runnable script should start, got \(outcome)")
            #expect(exits.awaitExit() == 2)
        }
    }

    /// Input: an approved probe script, pressed with nothing else. Expected: the child records an argument count of
    /// zero. Why: the file runs with no arguments, so a button can never pass text to its script.
    @Test("the script gets no arguments")
    func passesNoArguments() async throws {
        try await withScratchFolder { folder in
            let report = try await runProbe(in: folder)
            #expect(report.values["argc"] == "0")
        }
    }

    /// Input: an approved probe script pressed through a runner whose home is the test's home folder. Expected: the
    /// child's working folder is that home folder. Why: the working folder is the user's home, so a relative
    /// path in a script resolves where the user expects and never where Touchbara happens to be.
    @Test("the script runs in the home folder")
    func runsInTheHomeFolder() async throws {
        try await withScratchFolder { folder in
            let report = try await runProbe(in: folder)
            let home = folder.appending(path: "home", directoryHint: .isDirectory)
            #expect(report.values["cwd"] == physicalPath(of: home))
        }
    }

    /// Input: an approved probe script, with one descriptor inherited from this process. Expected: descriptors 0, 1
    /// and 2 are /dev/null, and no descriptor from 3 to 63 is open in the child. Why: the child must not hold the
    /// app's files or pipes, and its output must go nowhere.
    @Test("only stdin, stdout and stderr are open, and all three are /dev/null")
    func leavesOnlyStandardDescriptorsOpenOnDevNull() async throws {
        try await withScratchFolder { folder in
            let report = try await runProbe(in: folder)
            #expect(report.values["fd0"] == "null")
            #expect(report.values["fd1"] == "null")
            #expect(report.values["fd2"] == "null")
            #expect(report.openDescriptors.isEmpty, "the child holds descriptors \(report.openDescriptors)")
        }
    }

    /// Input: an approved probe script, pressed through a runner whose environment is the fixture. Expected: every
    /// variable the child has is one of the seven built ones or a name the shell adds itself, and the seven have the
    /// fixture's values. Why: the child is given the built list of variables, and nothing else may join it.
    @Test("the child's variables are the built list and nothing else")
    func passesOnlyTheBuiltVariables() async throws {
        try await withScratchFolder { folder in
            let report = try await runProbe(in: folder)
            let built = expectedBuiltVariables(
                home: folder.appending(path: "home", directoryHint: .isDirectory))
            for (name, value) in built {
                #expect(report.environment[name] == value, "\(name) should be \(value)")
            }
            let unexpected = Set(report.environment.keys).subtracting(built.keys).subtracting(shellAddedNames)
            #expect(unexpected.isEmpty, "the child has variables it should not: \(unexpected.sorted())")
        }
    }

    /// Input: an approved probe script, and every variable name in this test process's environment that the built
    /// list does not name. Expected: the child has none of those names. Why: Touchbara's own environment never reaches
    /// a script, so a shell started from the app cannot see the app's settings.
    @Test("none of the parent's variables reach the child")
    func passesNoneOfTheParentsVariables() async throws {
        try await withScratchFolder { folder in
            let report = try await runProbe(in: folder)
            let built = expectedBuiltVariables(
                home: folder.appending(path: "home", directoryHint: .isDirectory))
            let parentOnly = Set(ProcessInfo.processInfo.environment.keys)
                .subtracting(built.keys)
                .subtracting(shellAddedNames)
            let reached = parentOnly.intersection(report.environment.keys)
            #expect(reached.isEmpty, "parent variables reached the child: \(reached.sorted())")
        }
    }

    /// Input: script A opens a named pipe and waits there until the test writes to it. Script B exits at once.
    /// A is pressed, pressed again while it still runs, then B is pressed; after B ends the pipe is released.
    /// Expected: the second press of A answers alreadyRunning and starts nothing, B starts and ends, and A runs once
    /// and ends with exit code 0. A is free again once its exit code is reported. Why: a press
    /// during a run starts nothing new, and another button is not held up by it. The runner frees a run before it
    /// reports the exit code, so the check after the exit does not race the runner's cleanup.
    @Test("a second press of a running script starts nothing, and another button still runs")
    func secondPressWhileARealScriptRunsStartsNothing() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let gateURL = folder.appending(path: "gate")
            try makePipe(at: gateURL)
            let gate = try openGate(at: gateURL)
            defer { try? gate.close() }
            let waitingBody = """
                #!/bin/sh
                echo started >> '\(marker.path)'
                read _ < '\(gateURL.path)'
                echo finished >> '\(marker.path)'
                """
            let waiting = try writeScript(waitingBody + "\n", named: "wait.sh", in: folder)
            let quick = try writeScript(
                markerScript(writing: "quick", to: marker), named: "quick.sh", in: folder)
            let store = makeStore(enabled: true)
            try approve(waiting, in: store)
            try approve(quick, in: store)
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), terminal: TerminalRecorder())
            let waitingExit = ExitRecorder()
            let quickExit = ExitRecorder()
            let first = await pressButton(runner, id: "wait", path: waiting.path) { waitingExit.record($0) }
            try #require(first == .started, "the first press should start, got \(first)")
            #expect(runner.isRunning(id: "wait"))
            let second = await pressButton(runner, id: "wait", path: waiting.path) { _ in }
            #expect(second == .alreadyRunning)
            let other = await pressButton(runner, id: "quick", path: quick.path) { quickExit.record($0) }
            #expect(other == .started)
            #expect(quickExit.awaitExit() == 0)
            try gate.write(contentsOf: Data("go\n".utf8))
            #expect(waitingExit.awaitExit() == 0)
            let lines = try String(contentsOf: marker, encoding: .utf8).split(separator: "\n")
            #expect(lines.filter { $0 == "started" }.count == 1, "the script should start once")
            #expect(lines.filter { $0 == "finished" }.count == 1, "the script should finish once")
            #expect(lines.filter { $0 == "quick" }.count == 1, "the other button should run once")
            #expect(runner.isRunning(id: "wait") == false)
        }
    }

    /// Input: an executable file with no #! line whose contents would append "ran" to the marker if a shell ran them,
    /// pressed through the real spawner. Expected: the press answers refusedWithoutShell, the marker never appears and
    /// no Terminal window opens. Why: the system would start such a file through /bin/sh, which would
    /// run text that no check has judged.
    @Test("a file without a #! line never runs through a shell")
    func fileWithoutAShebangNeverRunsThroughAShell() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try writeScript(
                "echo ran >> '\(marker.path)'\n", named: "deploy.sh", in: folder)
            try approve(script, in: store)
            let terminal = TerminalRecorder()
            let runner = makeRunner(store: store, home: try makeHome(in: folder), terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .refusedWithoutShell)
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
            #expect(terminal.openedPaths.isEmpty)
        }
    }
}
