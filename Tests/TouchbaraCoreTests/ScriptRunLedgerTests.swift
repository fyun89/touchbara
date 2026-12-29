import Foundation
import Testing

@testable import TouchbaraCore

/// The script runs on the bar, one per button id, each held by the press that started it. A run that ends
/// after a newer press for the same id has started clears nothing, because its token no longer matches.
@Suite("Script runs on the bar, per button")
struct ScriptRunLedgerTests {
    /// Fixed tokens, so that each test names the press it means.
    private static let first = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private static let second = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!

    /// Input: one run begun for button "deploy". Expected: "deploy" is running and "backup" is not. Why: the running
    /// line belongs to the button that runs, and no other button shows it.
    @Test("a begun run is running for its own button id only")
    func runIsForItsOwnButton() {
        var ledger = ScriptRunLedger()
        ledger.begin("deploy", token: Self.first)
        #expect(ledger.isRunning("deploy"))
        #expect(!ledger.isRunning("backup"))
    }

    /// Input: a run begun, then ended with the token that started it. Expected: the end reports true and the button is
    /// no longer running. Why: the running line goes when its own run ends.
    @Test("ending a run with the token that started it clears its line")
    func endingTheCurrentRunClearsIt() {
        var ledger = ScriptRunLedger()
        ledger.begin("deploy", token: Self.first)
        let removed = ledger.end("deploy", token: Self.first)
        #expect(removed)
        #expect(!ledger.isRunning("deploy"))
    }

    /// Input: a run begun with the first press, a newer press begun for the same id, then the first run's exit with
    /// its own token. Expected: the exit clears nothing and reports false, and the newer run still shows. Why: an exit
    /// report that arrives late must not hide the line of a run that started after it.
    @Test("a late exit of an older run for the same button clears nothing")
    func lateExitOfAnOlderRunKeepsTheNewerLine() {
        var ledger = ScriptRunLedger()
        ledger.begin("deploy", token: Self.first)
        ledger.begin("deploy", token: Self.second)
        let removed = ledger.end("deploy", token: Self.first)
        #expect(removed == false)
        #expect(ledger.isRunning("deploy"))
    }

    /// Input: a run begun for "deploy", then the exit of "deploy" with a token that never began. Expected: nothing
    /// changes and the end reports false. Why: an unknown token is never allowed to clear a line.
    @Test("an exit with a token that never began clears nothing")
    func unknownTokenClearsNothing() {
        var ledger = ScriptRunLedger()
        ledger.begin("deploy", token: Self.first)
        let removed = ledger.end("deploy", token: Self.second)
        #expect(removed == false)
        #expect(ledger.isRunning("deploy"))
    }

    /// Input: an exit for an id that is not running. Expected: the end reports false and nothing else changes. Why:
    /// an exit that arrives after its run has been cleared must not fail or touch other buttons.
    @Test("an exit for an id that is not running changes nothing")
    func exitForIdleButtonChangesNothing() {
        var ledger = ScriptRunLedger()
        ledger.begin("backup", token: Self.first)
        let removed = ledger.end("deploy", token: Self.second)
        #expect(removed == false)
        #expect(ledger.isRunning("backup"))
    }

    /// Input: two buttons run at once, then the first ends. Expected: the first is no longer running and the second
    /// still is. Why: each button's run is its own, so one run ending does not stop the other's line.
    @Test("two buttons run at the same time and end on their own")
    func buttonsRunIndependently() {
        var ledger = ScriptRunLedger()
        ledger.begin("deploy", token: Self.first)
        ledger.begin("backup", token: Self.second)
        let removed = ledger.end("deploy", token: Self.first)
        #expect(removed)
        #expect(!ledger.isRunning("deploy"))
        #expect(ledger.isRunning("backup"))
    }

    /// Input: nothing begun, then one run begun and ended. Expected: isAnyRunning is false, true while the run is
    /// held, and false again after it ends. Why: the bar shows one running line while any script runs.
    @Test("isAnyRunning follows the runs that are held")
    func anyRunningFollowsTheRuns() {
        var ledger = ScriptRunLedger()
        #expect(!ledger.isAnyRunning)
        ledger.begin("deploy", token: Self.first)
        #expect(ledger.isAnyRunning)
        ledger.end("deploy", token: Self.first)
        #expect(!ledger.isAnyRunning)
    }

    /// Input: a run begun for "deploy" with the first token, then begun again with the second token and ended with
    /// the second. Expected: the second end clears the button. Why: a newer run replaces the token of its button, so
    /// the newest press is the one that clears the line.
    @Test("a newer run for the same button replaces the token that clears it")
    func newerRunReplacesTheToken() {
        var ledger = ScriptRunLedger()
        ledger.begin("deploy", token: Self.first)
        ledger.begin("deploy", token: Self.second)
        let removed = ledger.end("deploy", token: Self.second)
        #expect(removed)
        #expect(!ledger.isRunning("deploy"))
    }
}
