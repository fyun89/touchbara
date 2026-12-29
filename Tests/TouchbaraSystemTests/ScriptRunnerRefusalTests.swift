import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A press that the rule refuses starts nothing: the bar answers with the state's reason, no marker is written and
/// no Terminal window opens. These tests run real files through the real spawner, so a script that did run
/// would leave its marker behind.
@Suite("A press the rule refuses starts nothing")
@MainActor
struct ScriptRunnerRefusalTests {
    /// Input: one script in each state the rule can refuse (every ScriptState but runnable), pressed through the real
    /// spawner. Expected: the press answers that state, nothing starts, no Terminal window opens, and the marker file
    /// the script would write does not appear. Why: a refused script never runs, whatever the reason.
    @Test(
        "a refused state starts nothing and writes no marker",
        arguments: ScriptState.allCases.filter { $0 != .runnable })
    func refusedPressWritesNoMarker(state: ScriptState) async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let press = try situation(for: state, marker: marker, in: folder, store: store)
            let terminal = TerminalRecorder()
            let runner = makeRunner(store: store, home: try makeHome(in: folder), terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: press) { _ in }
            #expect(outcome == .refused(state))
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
            #expect(terminal.openedPaths.isEmpty)
        }
    }

    /// Input: an approved, executable file named deploy.sh whose first line is "#!/usr/bin/osascript", and whose
    /// body would create the marker if osascript ran it. Pressed with the switch on. Expected: the press answers
    /// appleScript, and the marker does not appear. Why: an AppleScript file is refused by its first line as
    /// well as by its name, so a renamed AppleScript file cannot run.
    @Test("an AppleScript first line is refused and writes no marker")
    func appleScriptByFirstLineWritesNoMarker() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let body = "#!/usr/bin/osascript\ndo shell script \"touch '\(marker.path)'\"\n"
            let script = try writeScript(body, named: "deploy.sh", in: folder)
            let store = makeStore(enabled: true)
            try approve(script, in: store)
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), terminal: TerminalRecorder())
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .refused(.appleScript))
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
        }
    }

    /// Input: an approved script, pressed with the switch off, then with the switch turned on, then pressed again.
    /// The runner is made before any of these changes. Expected: the press with the switch off answers off and
    /// writes nothing, and the press with the switch on starts the run. Why: the switch is read from the
    /// store at each press, never from a copy taken when the runner was made, and never from the config.
    @Test("the switch is read from the store at each press")
    func switchIsReadFromTheStoreAtEachPress() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let terminal = TerminalRecorder()
            let runner = makeRunner(store: store, home: try makeHome(in: folder), terminal: terminal)
            store.scriptButtonsEnabled = false
            let refused = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(refused == .refused(.off))
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
            store.scriptButtonsEnabled = true
            let exits = ExitRecorder()
            let started = await pressButton(runner, id: "deploy", path: script.path) { exits.record($0) }
            try #require(
                started == .started, "with the switch on again the press should start, got \(started)")
            #expect(exits.awaitExit() == 0)
            #expect(terminal.openedPaths.isEmpty)
        }
    }

    /// Input: a script approved at a fixed whole-second time, then rewritten with contents of the same length, and its
    /// modification time put back to that approved time. Expected: the press answers changed and writes no marker.
    /// Why: a press hashes the contents, so the same size and the same time are not enough to pass.
    @Test("changed contents with the same size and time are refused at the press")
    func changedContentsWithTheSameSizeAndTimeAreRefused() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let script = try writeScript(
                markerScript(writing: "old", to: marker), named: "deploy.sh", in: folder)
            let approvedTime = wholeSecondNow()
            try setModified(approvedTime, of: script)
            let store = makeStore(enabled: true)
            try approve(script, in: store)
            try overwrite(script, with: markerScript(writing: "new", to: marker))
            try setModified(approvedTime, of: script)
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), terminal: TerminalRecorder())
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .refused(.changed))
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
        }
    }

    /// Input: an approved, executable script that the inspector cannot open, because its open fails, pressed with the
    /// switch on. Expected: the press answers unreadable, nothing starts, and no marker or Terminal window appears.
    /// Why: a press whose contents cannot be read refuses. It must never pass with no hash in its place
    /// (fail closed).
    @Test("a file the press cannot read is refused, never run without its hash")
    func unreadableFileIsRefusedNotPassedWithoutAHash() async throws {
        try await withScratchFolder { folder in
            let marker = folder.appending(path: "marker.txt")
            let store = makeStore(enabled: true)
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let inspector = ScriptFileInspector(opener: { @Sendable (_: String, _: Int32) -> Int32 in -1 })
            let terminal = TerminalRecorder()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), inspector: inspector, terminal: terminal)
            let outcome = await pressButton(runner, id: "deploy", path: script.path) { _ in }
            #expect(outcome == .unreadable)
            #expect(FileManager.default.fileExists(atPath: marker.path) == false)
            #expect(terminal.openedPaths.isEmpty)
        }
    }
}

/// Sets up the situation for one refused state and returns the path to press. Each case builds only what its state
/// names, so that the press reaches that state and no other.
private func situation(
    for state: ScriptState, marker: URL, in folder: URL, store: UserDefaultsScriptApprovalStore
) throws -> String {
    store.scriptButtonsEnabled = state != .off
    switch state {
    case .off:
        return try approvedScript(named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            .path
    case .invalidPath:
        return "relative/deploy.sh"
    case .appleScript:
        return try writeScript(markerScript(writing: "ran", to: marker), named: "deploy.scpt", in: folder)
            .path
    case .missing:
        return folder.appending(path: "gone.sh").path
    case .notExecutable:
        let script = folder.appending(path: "deploy.sh")
        try overwrite(script, with: markerScript(writing: "ran", to: marker))
        try setPermissions(0o644, of: script)
        return script.path
    case .tooLarge:
        let script = folder.appending(path: "huge.sh")
        try makeOversizedScript(at: script, header: markerScript(writing: "ran", to: marker))
        return script.path
    case .notApproved:
        return try writeScript(markerScript(writing: "ran", to: marker), named: "deploy.sh", in: folder).path
    case .changed:
        let script = try approvedScript(
            named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
        try overwrite(script, with: markerScript(writing: "a longer change", to: marker))
        return script.path
    case .runnable:
        Issue.record("the runnable state is not a refusal, so it has no situation here")
        return folder.path
    }
}
