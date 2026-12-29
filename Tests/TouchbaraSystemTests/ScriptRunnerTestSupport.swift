import Darwin
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The variables a shell adds to a child on its own: PWD, SHLVL, the underscore name of the last command,
/// and OLDPWD. The tests allow these beside the built list, and no other name.
let shellAddedNames: Set<String> = ["PWD", "SHLVL", "_", "OLDPWD"]

/// Records the exit codes that a run reports. The real spawner reports from a background thread, so the record is
/// locked. A test waits on the semaphore for the child to end. The timeout only bounds a test that is failing.
final class ExitRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private let ended = DispatchSemaphore(value: 0)
    private var codes: [Int32] = []

    /// Records one exit code, then wakes the test that waits for it.
    func record(_ code: Int32) {
        lock.lock()
        codes.append(code)
        lock.unlock()
        ended.signal()
    }

    /// Waits for the next exit and returns its code, or nil when none came within `timeout` seconds.
    func awaitExit(timeout: TimeInterval = 30) -> Int32? {
        guard ended.wait(timeout: .now() + timeout) == .success else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return codes.isEmpty ? nil : codes.removeFirst()
    }
}

/// Stands in for the Terminal opener. Every test that could open a window gives one of these, so no test
/// opens a real Terminal window.
final class TerminalRecorder {
    private(set) var openedPaths: [String] = []

    /// Records the path that would have been opened in Terminal.
    func open(_ path: String) {
        openedPaths.append(path)
    }
}

/// Stands in for the disclaimed spawn. It records each request, including one that fails, and starts no process.
/// A test picks the error it throws, or lets the start succeed, and ends a started run with `finish`.
/// `beforeStart` runs before the start is decided, so a test can change the file between the hash and the start.
final class FakeScriptSpawner: ScriptSpawner {
    private(set) var requests: [ScriptSpawnRequest] = []
    private(set) var startedCount = 0
    var errorToThrow: ScriptSpawnError?
    var beforeStart: (@Sendable () -> Void)?
    private var exits: [@Sendable (Int32) -> Void] = []

    func spawn(_ request: ScriptSpawnRequest, onExit: @escaping @Sendable (Int32) -> Void) throws {
        requests.append(request)
        beforeStart?()
        if let errorToThrow {
            throw errorToThrow
        }
        startedCount += 1
        exits.append(onExit)
    }

    /// Ends the run that was started as the `index`th successful start, with exit code `code`.
    func finish(run index: Int, code: Int32) {
        exits[index](code)
    }
}

/// What a probe script recorded when it ran: its single values by name, each descriptor it found open from 3 to
/// 63, and the environment it was given.
struct ProbeReport {
    private(set) var values: [String: String] = [:]
    private(set) var openDescriptors: [Int] = []
    private(set) var environment: [String: String] = [:]

    /// Reads the facts file (one `name=value` per line, with `open=` repeated) and the environment file
    /// (`NAME=value` per line).
    init(facts: String, environment text: String) {
        for (name, value) in Self.pairs(in: facts) {
            if name == "open", let number = Int(value) {
                openDescriptors.append(number)
            } else {
                values[name] = value
            }
        }
        for (name, value) in Self.pairs(in: text) {
            environment[name] = value
        }
    }

    /// The `name=value` lines of `text`, split at the first equals sign. Lines without one are skipped.
    private static func pairs(in text: String) -> [(String, String)] {
        text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            return parts.count == 2 ? (parts[0], parts[1]) : nil
        }
    }
}

/// The home folder of a test: a folder named `home` inside the test's own temporary folder. It is created, and
/// nothing else is written there. The real home folder is never used.
func makeHome(in folder: URL) throws -> URL {
    let home = folder.appending(path: "home", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    return home
}

/// The environment a test gives a run: the test's home, fixed account values and a fixed list of path entries.
/// No test reads the real account, the real home folder or /etc/paths.
func fixtureEnvironment(home: URL) -> ScriptEnvironment {
    ScriptEnvironment(
        home: home.path, userName: "tester", shell: "/bin/zsh", language: "en_US.UTF-8",
        temporaryFolder: home.appending(path: "tmp").path,
        pathEntries: ["/usr/bin", "/bin", "/usr/sbin", "/sbin"])
}

/// The seven variables a child is given, written out from the fixture here so that the tests do not copy
/// the code under test. PATH is the fixture's path entries followed by /opt/homebrew/bin and /usr/local/bin.
func expectedBuiltVariables(home: URL) -> [String: String] {
    [
        "HOME": home.path,
        "USER": "tester",
        "LOGNAME": "tester",
        "TMPDIR": home.appending(path: "tmp").path,
        "LANG": "en_US.UTF-8",
        "SHELL": "/bin/zsh",
        "PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"
    ]
}

/// The request a spawn of `program` makes for the test's home: the built variables, and the home folder as the
/// working folder.
func spawnRequest(program: String, home: URL) -> ScriptSpawnRequest {
    ScriptSpawnRequest(
        program: program, environment: expectedBuiltVariables(home: home), workingDirectory: home.path)
}

/// The real approval store over in-memory preferences. The switch and the approvals behave as in the app, and no
/// test reaches the real preferences.
func makeStore(enabled: Bool) -> UserDefaultsScriptApprovalStore {
    let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
    store.scriptButtonsEnabled = enabled
    return store
}

/// A runner for one test. Unless a test passes its own, it uses the real inspector and the real spawner, the
/// test's home and the fixture environment. The Terminal opener only records, so a test can check whether a
/// window would have opened. The runner is main-actor isolated, so the helper that makes it is too.
@MainActor
func makeRunner(
    store: any ScriptApprovalStore, home: URL, spawner: any ScriptSpawner = PosixScriptSpawner(),
    runningMajor: Int = ScriptRunner.provenMajor, inspector: ScriptFileInspector = ScriptFileInspector(),
    terminal: TerminalRecorder
) -> ScriptRunner {
    ScriptRunner(
        inspector: inspector, approvals: store, spawner: spawner, environment: fixtureEnvironment(home: home),
        runningMajor: runningMajor, openInTerminal: terminal.open)
}

/// A shell script that appends `word` to the marker file when it runs, then exits with `status`. The marker is how
/// a test sees that a script ran, since the child's output goes to /dev/null.
func markerScript(writing word: String, to marker: URL, exitingWith status: Int = 0) -> String {
    "#!/bin/sh\necho \(word) >> '\(marker.path)'\nexit \(status)\n"
}

/// A shell script that records what the system gave it. It writes to `facts`: its argument count, its working
/// folder (`pwd -P`), whether descriptors 0, 1 and 2 are /dev/null, and each descriptor from 3 to 63 that is open.
/// It writes its environment to `environment`.
func probeScript(facts: URL, environment: URL) -> String {
    """
    #!/bin/sh
    report='\(facts.path)'
    printf 'argc=%s\\n' "$#" >> "$report"
    printf 'cwd=%s\\n' "$(pwd -P)" >> "$report"
    for fd in 0 1 2; do
        if [ /dev/fd/$fd -ef /dev/null ]; then state=null; else state=other; fi
        printf 'fd%s=%s\\n' "$fd" "$state" >> "$report"
    done
    i=3
    while [ $i -lt 64 ]; do
        if [ -e /dev/fd/$i ]; then printf 'open=%s\\n' "$i" >> "$report"; fi
        i=$((i + 1))
    done
    env >> '\(environment.path)'
    """
}

/// Writes a runnable script named `name` in `folder` that appends `word` to `marker`, and approves it in `store`
/// the way Add or OK does. Returns the script's URL.
func approvedScript(
    named name: String, writing word: String, to marker: URL, in folder: URL, store: any ScriptApprovalStore
) throws -> URL {
    let script = try writeScript(markerScript(writing: word, to: marker), named: name, in: folder)
    try approve(script, in: store)
    return script
}

/// Writes an executable file of exactly the cap plus one byte, whose first bytes are `header`. The rest is a hole,
/// so no disk space is used.
func makeOversizedScript(at url: URL, header: String) throws {
    try makeSparseFile(at: url, size: ScriptRule.maximumCheckedSize + 1)
    let handle = try FileHandle(forWritingTo: url)
    try handle.write(contentsOf: Data(header.utf8))
    try handle.close()
    try setPermissions(0o755, of: url)
}

/// The path with its links resolved, which is how the shell reports its working folder (`pwd -P`).
func physicalPath(of url: URL) -> String {
    guard let resolved = realpath(url.path, nil) else { return url.path }
    defer { free(resolved) }
    return String(cString: resolved)
}

/// Creates a named pipe at `url`. A script that reads from it waits there until a writer writes.
func makePipe(at url: URL) throws {
    guard mkfifo(url.path, 0o600) == 0 else {
        throw POSIXError(POSIXError.Code(rawValue: errno) ?? .EIO)
    }
}

/// Opens a named pipe for reading and writing. Opened this way, the open never waits for a reader, and the pipe
/// keeps what is written until a script reads it.
func openGate(at url: URL) throws -> FileHandle {
    let descriptor = open(url.path, O_RDWR)
    guard descriptor >= 0 else {
        throw POSIXError(POSIXError.Code(rawValue: errno) ?? .EIO)
    }
    return FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
}

/// Starts a press on button `id` at `path` and returns at once. The press is decided on a background thread, so its
/// outcome is awaited through the returned closure, which returns when the press has reported. `onExit` is the exit
/// callback of the run the press starts, if it starts one.
@MainActor
func beginPress(
    _ runner: ScriptRunner, id: String, path: String, onExit: @escaping @Sendable (Int32) -> Void = { _ in }
) -> @MainActor () async -> ScriptPressOutcome {
    let (stream, continuation) = AsyncStream.makeStream(of: ScriptPressOutcome.self)
    runner.run(id: id, path: path, onExit: onExit) { outcome in
        continuation.yield(outcome)
        continuation.finish()
    }
    return {
        for await outcome in stream {
            return outcome
        }
        Issue.record("the press never reported an outcome")
        return .unreadable
    }
}

/// Presses button `id` at `path` and returns the outcome the press reports. It is `beginPress` followed by the wait.
@MainActor
func pressButton(
    _ runner: ScriptRunner, id: String, path: String, onExit: @escaping @Sendable (Int32) -> Void = { _ in }
) async -> ScriptPressOutcome {
    await beginPress(runner, id: id, path: path, onExit: onExit)()
}

/// Runs `body` with a fresh folder under the system temporary directory and removes it afterwards. It is the async
/// twin of `withTemporaryDirectory`, for tests that await a press. It is main-actor isolated, like the suites that call
/// it, so the body is never sent across an isolation boundary.
@MainActor
func withScratchFolder(_ body: (URL) async throws -> Void) async throws {
    let directory = FileManager.default.temporaryDirectory
        .appending(path: "touchbara-system-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer {
        do {
            try FileManager.default.removeItem(at: directory)
        } catch {
            Issue.record("could not remove \(directory.path): \(error)")
        }
    }
    try await body(directory)
}

/// Runs the probe script as a press would: through the real spawner, with the test's home and one inheritable
/// descriptor open in this process, which the child must not inherit. It waits for the child to end and returns
/// what it recorded.
@MainActor
func runProbe(in folder: URL) async throws -> ProbeReport {
    let home = try makeHome(in: folder)
    let facts = folder.appending(path: "facts.txt")
    let environment = folder.appending(path: "environment.txt")
    let store = makeStore(enabled: true)
    let script = try writeScript(
        probeScript(facts: facts, environment: environment), named: "probe.sh", in: folder)
    try approve(script, in: store)
    let leakedFile = folder.appending(path: "inheritable.txt")
    try Data().write(to: leakedFile)
    let leaked = open(leakedFile.path, O_RDONLY)
    try #require(leaked >= 0, "the test could not open its inheritable descriptor")
    defer { close(leaked) }
    let runner = makeRunner(store: store, home: home, terminal: TerminalRecorder())
    let exits = ExitRecorder()
    let outcome = await pressButton(runner, id: "probe", path: script.path) { exits.record($0) }
    try #require(outcome == .started, "the probe should start, got \(outcome)")
    try #require(exits.awaitExit() == 0, "the probe should end with exit code 0")
    let factsText = try String(contentsOf: facts, encoding: .utf8)
    let environmentText = try String(contentsOf: environment, encoding: .utf8)
    return ProbeReport(facts: factsText, environment: environmentText)
}
