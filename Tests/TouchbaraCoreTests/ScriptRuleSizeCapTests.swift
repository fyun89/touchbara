import Foundation
import Testing

@testable import TouchbaraCore

/// The size cap. The largest script the check reads and hashes is one named constant, 50 MB, and the
/// boundary is exact. A larger script is `tooLarge` before its approval or hash is looked at, so it is never
/// hashed.
@Suite("The 50 MB cap on the scripts that are checked")
struct ScriptRuleSizeCapTests {
    /// Input: the named constant. Expected: 52,428,800 bytes, which is 50 times 1024 times 1024. Why: one
    /// constant holds the cap, and its value is fixed.
    @Test("the cap is 50 MB, as one named constant")
    func capIsFiftyMegabytes() {
        #expect(ScriptRule.maximumCheckedSize == 52_428_800)
    }

    /// Input: an approved script of exactly the cap, read at draw (no hash). Expected: runnable. Why: the cap
    /// is inclusive, so a script of exactly 50 MB is checked and may run.
    @Test("a script of exactly the cap is checked, and may run when approved")
    func exactlyAtTheCapIsChecked() {
        let cap = ScriptRule.maximumCheckedSize
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(size: cap), forPath: ScriptFixtures.scriptPath)
        let facts = ScriptFixtures.facts(size: cap)
        #expect(ScriptFixtures.state(facts, approvals: approvals) == .runnable)
    }

    /// Input: an approved script one byte over the cap, read at draw (no hash), with an approval that records
    /// that size. Expected: too large. Why: a larger script is never checked or hashed, so its approval cannot
    /// make it run.
    @Test("a script one byte over the cap is too large, even when approved")
    func oneByteOverTheCapIsTooLarge() {
        let over = ScriptRule.maximumCheckedSize + 1
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(size: over), forPath: ScriptFixtures.scriptPath)
        let facts = ScriptFixtures.facts(size: over)
        #expect(ScriptFixtures.state(facts, approvals: approvals) == .tooLarge)
    }
}
