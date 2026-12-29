import Darwin
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The arguments a spawn gives its child. A request with arguments starts its program with them, in the order given,
/// after the program's own name, with no shell in between. A script button's request gives none.
@Suite("The disclaimed spawn passes arguments to its child")
struct PosixScriptSpawnerArgumentsTests {
    /// Input: the real spawner asked to start /bin/test with the arguments `2 -gt 1`. Expected: the exit callback
    /// receives 0. Why: a comparison that holds exits 0 only when the child reads its arguments in order. Reversed,
    /// the same arguments read `1 -gt 2`, which exits 1, so this test fails when the order is reversed.
    @Test("arguments reach the child in order, and a comparison that holds exits 0")
    func argumentsReachTheChildInOrder() throws {
        try withTemporaryDirectory { folder in
            let request = testRequest(
                program: "/bin/test", arguments: ["2", "-gt", "1"], home: try makeHome(in: folder))
            let exits = ExitRecorder()
            try PosixScriptSpawner().spawn(request) { exits.record($0) }
            #expect(exits.awaitExit() == 0)
        }
    }

    /// Input: the real spawner asked to start /bin/test with the arguments `1 -gt 2`. Expected: the exit callback
    /// receives 1. Why: a comparison that does not hold exits 1, so the status the caller sees comes from the child's
    /// reading of its arguments. Reversed, the same arguments read `2 -gt 1`, which exits 0, so this test fails then.
    @Test("a comparison that does not hold exits 1, so the status comes from the arguments")
    func failingComparisonExitsOne() throws {
        try withTemporaryDirectory { folder in
            let request = testRequest(
                program: "/bin/test", arguments: ["1", "-gt", "2"], home: try makeHome(in: folder))
            let exits = ExitRecorder()
            try PosixScriptSpawner().spawn(request) { exits.record($0) }
            #expect(exits.awaitExit() == 1)
        }
    }

    /// Input: a request built with no arguments. Expected: its arguments list is empty. Why: a request that names only
    /// a program starts it with nothing beyond its own name, so every existing request keeps its meaning.
    @Test("a request built without arguments has none")
    func requestWithoutArgumentsHasNone() {
        let request = ScriptSpawnRequest(program: "/bin/test", environment: [:], workingDirectory: "/")
        #expect(request.arguments.isEmpty)
    }

    /// Input: a script button pressed through the runner, with its file approved and the fake spawner in place of the
    /// real one. Expected: the press starts, and the one request the spawner receives has no arguments. Why: a script
    /// button never passes arguments to its file, so the arguments that app commands need never reach a script.
    @Test("a script button's request carries no arguments")
    @MainActor
    func scriptRequestCarriesNoArguments() async throws {
        try await withScratchFolder { folder in
            let store = makeStore(enabled: true)
            let marker = folder.appending(path: "marker.txt")
            let script = try approvedScript(
                named: "deploy.sh", writing: "ran", to: marker, in: folder, store: store)
            let spawner = FakeScriptSpawner()
            let runner = makeRunner(
                store: store, home: try makeHome(in: folder), spawner: spawner, terminal: TerminalRecorder())
            let outcome = await pressButton(runner, id: "script-deploy", path: script.path)
            #expect(outcome == .started)
            #expect(spawner.requests.count == 1)
            #expect(spawner.requests.allSatisfy { $0.arguments.isEmpty })
        }
    }
}

/// The request a test starts: the program, its arguments, the variables of the test's fixture environment, and the
/// test's home folder as the working folder.
private func testRequest(program: String, arguments: [String], home: URL) -> ScriptSpawnRequest {
    ScriptSpawnRequest(
        program: program, environment: expectedBuiltVariables(home: home), workingDirectory: home.path,
        arguments: arguments)
}
