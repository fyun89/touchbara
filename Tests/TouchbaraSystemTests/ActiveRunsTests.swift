import Foundation
import Testing

@testable import TouchbaraSystem

/// The ids with a press or a run in progress. A claim is one atomic step, so a press for an id that is
/// already held starts nothing, and an id is free again as soon as its run ends.
@Suite("Active runs")
struct ActiveRunsTests {
    /// Input: an empty set of runs, and the id "app.herdr.agents" claimed twice. Expected: the first claim
    /// succeeds and the second is refused. Why: a button runs one press at a time, so a second press while
    /// the first holds the id must start nothing.
    @Test("a second claim of a held id is refused")
    func secondClaimIsRefused() {
        let runs = ActiveRuns()
        #expect(runs.claim("app.herdr.agents"))
        #expect(!runs.claim("app.herdr.agents"))
    }

    /// Input: an id claimed, refused a second time, then ended once. Expected: the refused claim changes
    /// nothing, so the id stays held until the end, and it is free after the end. Why: a refused press must
    /// not free the run that holds the id.
    @Test("a refused claim changes nothing, and one end frees the id")
    func refusedClaimLeavesTheHoldAlone() {
        let runs = ActiveRuns()
        #expect(runs.claim("app.herdr.agents"))
        #expect(!runs.claim("app.herdr.agents"))
        #expect(runs.contains("app.herdr.agents"))
        runs.end("app.herdr.agents")
        #expect(!runs.contains("app.herdr.agents"))
    }

    /// Input: an id claimed and ended, then claimed again. Expected: the second claim succeeds. Why: a run
    /// that has ended frees its button for the next press.
    @Test("ending a run frees its id for a new claim")
    func endFreesTheIDForANewClaim() {
        let runs = ActiveRuns()
        #expect(runs.claim("app.herdr.tabs"))
        runs.end("app.herdr.tabs")
        #expect(runs.claim("app.herdr.tabs"))
    }

    /// Input: an end for an id that nobody holds, then a claim of that id, then an end for a different id.
    /// Expected: the end of an unclaimed id does nothing and does not fail, and the held id stays held. Why:
    /// a late or repeated end must never free a run that another press holds.
    @Test("ending an id that nobody holds changes nothing")
    func endOfUnclaimedIDIsHarmless() {
        let runs = ActiveRuns()
        runs.end("app.herdr.sidebar")
        #expect(runs.claim("app.herdr.sidebar"))
        runs.end("app.herdr.split-right")
        #expect(runs.contains("app.herdr.sidebar"))
    }

    /// Input: two different ids claimed, then one of them ended. Expected: both claims succeed, and only the
    /// ended id is freed. Why: each button holds its own id, so one run never blocks or frees another.
    @Test("different ids are held independently")
    func differentIDsAreIndependent() {
        let runs = ActiveRuns()
        #expect(runs.claim("app.herdr.tabs"))
        #expect(runs.claim("app.herdr.sidebar"))
        runs.end("app.herdr.tabs")
        #expect(!runs.contains("app.herdr.tabs"))
        #expect(runs.contains("app.herdr.sidebar"))
    }

    /// Input: 500 concurrent claims of one id, counting the ones that succeed. Expected: exactly one
    /// succeeds. Why: a press and a run's end happen on different threads, so the claim must be one atomic
    /// step, or two presses could start the same button twice.
    @Test("concurrent claims of one id let exactly one through")
    func concurrentClaimsLetExactlyOneThrough() {
        let runs = ActiveRuns()
        let wins = Counter()
        DispatchQueue.concurrentPerform(iterations: 500) { _ in
            if runs.claim("app.herdr.split-right") {
                wins.increment()
            }
        }
        #expect(wins.value == 1)
    }
}

/// A count that several threads may bump at once, for the concurrent claim test.
private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }

    func increment() {
        lock.lock()
        defer { lock.unlock() }
        count += 1
    }
}
