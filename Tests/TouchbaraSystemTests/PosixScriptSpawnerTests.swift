import Darwin
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A disclaim call that fails: it returns 22 and sets nothing on the attribute.
private func failingDisclaim(_ attribute: UnsafeMutablePointer<posix_spawnattr_t?>, _ flag: Bool) -> Int32 {
    22
}

/// The disclaimed spawn itself. It throws before any child exists when the disclaim call is missing or
/// fails, and it reports the error number of a start that fails. A started child reports its exit code.
@Suite("The disclaimed spawn")
struct PosixScriptSpawnerTests {
    /// Input: a spawner whose lookup finds no disclaim call, asked to start a program that does not exist. Expected:
    /// the spawn throws disclaimUnavailable, not the missing program's ENOENT. Why: the disclaim call is set up before
    /// posix_spawn, so without it no child is ever started. The missing program shows that order without a race.
    @Test("a missing disclaim symbol fails before any spawn")
    func missingDisclaimSymbolFailsBeforeSpawn() throws {
        try withTemporaryDirectory { folder in
            let spawner = PosixScriptSpawner(lookupDisclaimCall: { nil })
            let program = folder.appending(path: "missing.sh").path
            let request = spawnRequest(program: program, home: try makeHome(in: folder))
            #expect(throws: ScriptSpawnError.disclaimUnavailable) {
                try spawner.spawn(request) { _ in }
            }
        }
    }

    /// Input: a spawner whose disclaim call returns 22, asked to start a program that does not exist. Expected: the
    /// spawn throws disclaimFailed(22). Why: a failed disclaim call stops the spawn before posix_spawn, and its code
    /// reaches the caller, so the failure can be recorded with its reason.
    @Test("a failing disclaim call throws its code before any spawn")
    func failingDisclaimCallFailsBeforeSpawn() throws {
        try withTemporaryDirectory { folder in
            let spawner = PosixScriptSpawner(lookupDisclaimCall: { failingDisclaim })
            let program = folder.appending(path: "missing.sh").path
            let request = spawnRequest(program: program, home: try makeHome(in: folder))
            #expect(throws: ScriptSpawnError.disclaimFailed(22)) {
                try spawner.spawn(request) { _ in }
            }
        }
    }

    /// Input: the real spawner, asked to start a program that does not exist. Expected: the spawn throws
    /// spawnFailed with ENOENT. Why: a start that fails reports the system's reason, so a missing file can be told
    /// apart from a file that was refused.
    @Test("a missing program throws the system's error number")
    func missingProgramThrowsENOENT() throws {
        try withTemporaryDirectory { folder in
            let program = folder.appending(path: "missing.sh").path
            let request = spawnRequest(program: program, home: try makeHome(in: folder))
            #expect(throws: ScriptSpawnError.spawnFailed(ENOENT)) {
                try PosixScriptSpawner().spawn(request) { _ in }
            }
        }
    }

    /// Input: the real spawner, asked to start an executable file with no #! line that would append "ran" to a
    /// marker. Expected: the spawn throws spawnFailed with ENOEXEC, and the marker never appears. Why: the system
    /// refuses such a file without a shell, and the spawner must report that instead of handing the file to a
    /// shell.
    @Test("a file without a #! line throws ENOEXEC and never reaches a shell")
    func fileWithoutAShebangThrowsENOEXEC() throws {
        try withTemporaryDirectory { folder in
            let marker = folder.appending(path: "marker.txt")
            let script = try writeScript("echo ran >> '\(marker.path)'\n", named: "deploy.sh", in: folder)
            let request = spawnRequest(program: script.path, home: try makeHome(in: folder))
            #expect(throws: ScriptSpawnError.spawnFailed(ENOEXEC)) {
                try PosixScriptSpawner().spawn(request) { _ in }
            }
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
        }
    }

    /// Input: the real spawner, asked to start an executable that appends "ran" to a marker and exits with status 3.
    /// Expected: the spawn does not throw, the marker holds "ran", and the exit callback receives 3. Why: a started
    /// child runs the file itself, and its exit code reaches the caller, which is how a failing script is reported.
    @Test("a started child runs the file and reports its exit code")
    func startedChildRunsTheFileAndReportsItsExitCode() throws {
        try withTemporaryDirectory { folder in
            let marker = folder.appending(path: "marker.txt")
            let body = markerScript(writing: "ran", to: marker, exitingWith: 3)
            let script = try writeScript(body, named: "deploy.sh", in: folder)
            let request = spawnRequest(program: script.path, home: try makeHome(in: folder))
            let exits = ExitRecorder()
            try PosixScriptSpawner().spawn(request) { exits.record($0) }
            #expect(exits.awaitExit() == 3)
            let written = try String(contentsOf: marker, encoding: .utf8)
            #expect(written == "ran\n")
        }
    }

    /// Input: two gated children started by the real spawner: one through the real disclaim call, one through
    /// a lookup whose disclaim call does nothing. Each child writes its process id, then waits for the test.
    /// Expected: the disclaimed child is its own responsible process, and the other child is not. Why: the
    /// disclaim keeps a script from sharing Touchbara's permissions. This test shows the real spawner's flag
    /// works, and it fails if the flag is changed.
    @Test("a real child is its own responsible process, and a child spawned without the disclaim is not")
    func disclaimedChildIsItsOwnResponsibleProcess() throws {
        try withTemporaryDirectory { folder in
            let symbol = try #require(
                dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid"),
                "responsibility_get_pid_responsible_for_pid is not in this process")
            let responsible = unsafeBitCast(symbol, to: ResponsibleProcessFunction.self)
            let disclaimed = try startGatedChild(PosixScriptSpawner(), named: "disclaimed", in: folder)
            let undisclaimed = try startGatedChild(
                PosixScriptSpawner(lookupDisclaimCall: { { _, _ in 0 } }), named: "undisclaimed", in: folder)
            defer {
                try? disclaimed.release()
                try? undisclaimed.release()
                _ = disclaimed.exits.awaitExit()
                _ = undisclaimed.exits.awaitExit()
            }
            #expect(responsible(disclaimed.pid) == disclaimed.pid)
            #expect(responsible(undisclaimed.pid) != undisclaimed.pid)
        }
    }

    /// Input: a gated child started by the real spawner. It writes its process id, then waits for the test.
    /// Expected: the child's process group differs from the test process's group.
    /// Why: a script that signals its own group, as `kill 0` does, signals every process in it.
    /// A child that shared Touchbara's group would quit Touchbara with the script. The test only compares
    /// group ids and sends no signal, so it cannot signal its own group.
    @Test("a real child runs in its own process group, not in Touchbara's")
    func childRunsInItsOwnProcessGroup() throws {
        try withTemporaryDirectory { folder in
            let child = try startGatedChild(PosixScriptSpawner(), named: "grouped", in: folder)
            defer {
                try? child.release()
                _ = child.exits.awaitExit()
            }
            let childGroup = getpgid(child.pid)
            try #require(childGroup > 0, "getpgid could not read the child's process group")
            #expect(childGroup != getpgrp())
        }
    }

    /// Input: the real spawner, asked to start an executable that appends "ran" to a marker, with its exit callback
    /// written as a closure in a main-actor context. Expected: the callback receives exit code 0 on the spawner's
    /// background thread, and the process does not trap. Why: the spawner reports the exit from a background thread, so
    /// its callback must be Sendable. A callback that inherits the main actor traps there with SIGTRAP.
    @Test("an exit callback written on the main actor is still called from the background thread")
    @MainActor
    func mainActorCallbackIsCalledFromTheBackgroundThread() throws {
        try withTemporaryDirectory { folder in
            let marker = folder.appending(path: "marker.txt")
            let script = try writeScript(
                markerScript(writing: "ran", to: marker), named: "deploy.sh", in: folder)
            let request = spawnRequest(program: script.path, home: try makeHome(in: folder))
            let exits = ExitRecorder()
            try PosixScriptSpawner().spawn(request) { exits.record($0) }
            #expect(exits.awaitExit() == 0)
        }
    }
}

/// The C signature of the responsible-process call that the kernel offers.
private typealias ResponsibleProcessFunction = @convention(c) (pid_t) -> pid_t

/// A child that writes its process id to a named pipe, then waits until the test writes to its gate.
private struct GatedChild {
    let pid: pid_t
    let gate: FileHandle
    let exits: ExitRecorder

    /// Lets the child go on, so it ends and reports its exit code.
    func release() throws {
        try gate.write(contentsOf: Data("go\n".utf8))
    }
}

/// Starts a gated child with `spawner` in `folder`, and returns it once the child has written its process id.
private func startGatedChild(
    _ spawner: PosixScriptSpawner, named name: String, in folder: URL
) throws -> GatedChild {
    let gateURL = folder.appending(path: "\(name)-gate")
    let pidURL = folder.appending(path: "\(name)-pid")
    try makePipe(at: gateURL)
    try makePipe(at: pidURL)
    let gate = try openGate(at: gateURL)
    let pidPipe = try openGate(at: pidURL)
    defer { try? pidPipe.close() }
    let body = "#!/bin/sh\necho $$ > '\(pidURL.path)'\nread _ < '\(gateURL.path)'\n"
    let script = try writeScript(body, named: "\(name).sh", in: folder)
    let request = spawnRequest(program: script.path, home: try makeHome(in: folder))
    let exits = ExitRecorder()
    try spawner.spawn(request) { exits.record($0) }
    return GatedChild(pid: try readProcessId(from: pidPipe), gate: gate, exits: exits)
}

/// Reads the process id a child wrote to `pipe`. The pipe is open for reading and writing, so the child's write never
/// waits. The wait is at most 30 seconds, so a child that never writes fails the test instead of hanging it. The
/// bytes come from one read(2) call: FileHandle.read(upToCount:) waits for all of the count or for the end of the
/// file, and a pipe held open for writing here never ends, so that call hung the first run of this test.
private func readProcessId(from pipe: FileHandle) throws -> pid_t {
    var waiting = pollfd(fd: pipe.fileDescriptor, events: Int16(POLLIN), revents: 0)
    guard poll(&waiting, 1, 30_000) == 1 else { throw POSIXError(.ETIMEDOUT) }
    var buffer = [UInt8](repeating: 0, count: 64)
    let count = read(pipe.fileDescriptor, &buffer, buffer.count)
    guard count > 0, let text = String(bytes: buffer.prefix(count), encoding: .utf8),
        let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
    else { throw POSIXError(.EINVAL) }
    return pid
}
