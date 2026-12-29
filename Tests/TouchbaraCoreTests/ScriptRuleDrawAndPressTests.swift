import Foundation
import Testing

@testable import TouchbaraCore

/// The two reads of a script. A draw compares the size and the modification time with the approval and
/// never needs a hash. A press also compares the hash.
@Suite("Draw-time and press-time checks of a script")
struct ScriptRuleDrawAndPressTests {
    /// Input: the draw-time facts of the fixture script (no hash) against its approval. Expected: runnable.
    /// Control: the press facts with a different hash. Expected: changed. Why: the bar draws often, so a draw
    /// compares size and time only and never reads the contents.
    @Test("a draw compares size and time, and needs no hash")
    func drawNeedsNoHash() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        #expect(ScriptFixtures.state(ScriptFixtures.facts(), approvals: approvals) == .runnable)
        let other = ScriptFixtures.facts(contentHash: ScriptFixtures.otherHash)
        #expect(ScriptFixtures.state(other, approvals: approvals) == .changed, "a different hash is changed")
    }

    /// Input: press facts whose hash differs from the approval while the size and time match. Expected:
    /// changed. Control: the same facts with the approved hash, runnable. Why: an edit that keeps the size and
    /// the modification time is caught only by the hash, which a press reads.
    @Test("a press catches an edit that keeps the size and the modification time")
    func pressCatchesSameSizeAndTimeEdit() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let edited = ScriptFixtures.facts(contentHash: ScriptFixtures.otherHash)
        #expect(ScriptFixtures.state(edited, approvals: approvals) == .changed)
        let unchanged = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        #expect(
            ScriptFixtures.state(unchanged, approvals: approvals) == .runnable, "the control must be runnable"
        )
    }

    /// Input: a script touched one second after its approval, read at draw (no hash) and at press (the
    /// approved hash), then the same contents at the approved time (control). Expected: changed for the draw,
    /// changed for the press, runnable for the control. Why: a file whose time changed is changed until the
    /// user approves it again, even when its contents are the same.
    @Test("a touched script with the same contents is changed until it is approved again")
    func touchedScriptIsChanged() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let later = ScriptFixtures.scriptModified.addingTimeInterval(1)
        #expect(ScriptFixtures.state(ScriptFixtures.facts(modified: later), approvals: approvals) == .changed)
        let laterPress = ScriptFixtures.facts(modified: later, contentHash: ScriptFixtures.goodHash)
        #expect(ScriptFixtures.state(laterPress, approvals: approvals) == .changed)
        let control = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        #expect(
            ScriptFixtures.state(control, approvals: approvals) == .runnable, "the control must be runnable")
    }
}
