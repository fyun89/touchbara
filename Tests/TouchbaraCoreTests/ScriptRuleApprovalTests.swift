import Foundation
import Testing

@testable import TouchbaraCore

/// Approvals are kept per path and come only from a read that hashed the file. An approval for
/// one path never approves another, and a draw never makes one.
@Suite("Approvals of a script")
struct ScriptRuleApprovalTests {
    /// Input: an approval for "/scripts/a.sh" with the fixture contents, then the same contents, size and time
    /// at "/scripts/b.sh" (control: "/scripts/a.sh" itself). Expected: the copy is not approved and the
    /// original is runnable. Why: a copy of an approved script somewhere else has to be approved by its own
    /// path, which is the edge case of the same hash at another path.
    @Test("an approval for one path does not approve another path with the same contents")
    func sameContentsAtAnotherPathIsNotApproved() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: "/scripts/a.sh")
        let facts = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        let control = ScriptFixtures.state(facts, approvals: approvals, path: "/scripts/a.sh")
        #expect(control == .runnable, "the control must be runnable")
        #expect(ScriptFixtures.state(facts, approvals: approvals, path: "/scripts/b.sh") == .notApproved)
    }

    /// Input: hashed facts of the fixture script. Expected: an approval that holds that hash, the size and the
    /// modification time. Why: Add and OK record what they read, so the approval is for the file the user saw.
    @Test("an approval made from hashed facts records their hash, size and modification time")
    func approvalRecordsWhatWasRead() {
        let facts = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        let approval = ScriptApproval(approving: facts)
        #expect(approval?.sha256 == ScriptFixtures.goodHash)
        #expect(approval?.size == ScriptFixtures.scriptSize)
        #expect(approval?.modificationDate == ScriptFixtures.scriptModified)
    }

    /// Input: draw-time facts of an existing script, which carry no hash. Expected: no approval. Control: the
    /// same facts with a hash give an approval. Why: a draw never approves; only Add or OK, which hash the file,
    /// may write an approval (fail closed).
    @Test("a draw-time read never makes an approval")
    func drawTimeReadMakesNoApproval() {
        let drawn = ScriptApproval(approving: ScriptFixtures.facts())
        #expect(drawn == nil)
        let hashed = ScriptApproval(approving: ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash))
        #expect(hashed != nil, "the control must make an approval")
    }

    /// Input: hashed facts of a file that is not there. Expected: no approval. Control: the same facts for a
    /// file that is there. Why: an approval must name a file that exists, so a stale hash cannot approve a
    /// missing script.
    @Test("a missing file never makes an approval")
    func missingFileMakesNoApproval() {
        let missing = ScriptFixtures.facts(exists: false, contentHash: ScriptFixtures.goodHash)
        #expect(ScriptApproval(approving: missing) == nil)
        let present = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        #expect(ScriptApproval(approving: present) != nil, "the control must make an approval")
    }
}
