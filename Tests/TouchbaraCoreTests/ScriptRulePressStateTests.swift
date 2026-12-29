import Foundation
import Testing

@testable import TouchbaraCore

/// The press decision: a press never answers runnable without the hash of the contents. Draw
/// facts carry no hash, so the draw answer `state` may say runnable while `pressState` must not.
@Suite("The press decision needs the hash of the contents")
struct ScriptRulePressStateTests {
    /// Input: the draw facts of the fixture script (no hash) against its approval, with the switch on.
    /// Expected: the draw answer is runnable, the press answer is changed, and `canStart` refuses the run.
    /// Why: a draw has no hash, so a press that took the draw's facts could run contents that changed with
    /// the same size and time.
    @Test("draw facts that match the approval are refused by the press decision")
    func drawFactsAreRefusedByThePress() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let drawn = ScriptFixtures.facts()
        #expect(
            ScriptFixtures.state(drawn, approvals: approvals) == .runnable, "the draw still reads runnable")
        let pressed = ScriptRule.pressState(
            path: ScriptFixtures.scriptPath, facts: drawn, approvals: approvals, enabled: true)
        #expect(pressed == .changed, "a press with no hash is changed, never runnable")
        #expect(ScriptRule.canStart(pressed, runIsActive: false) == false, "nothing starts")
    }

    /// Input: the press facts of the fixture script, carrying the approved hash (control: the same facts
    /// without a hash are refused above). Expected: runnable from the press decision, and `canStart` allows
    /// the run. Why: the press decision must still let an unchanged script run.
    @Test("press facts with the approved hash run")
    func pressFactsWithTheHashRun() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let hashed = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        let pressed = ScriptRule.pressState(
            path: ScriptFixtures.scriptPath, facts: hashed, approvals: approvals, enabled: true)
        #expect(pressed == .runnable, "the control: an unchanged script runs")
        #expect(ScriptRule.canStart(pressed, runIsActive: false))
    }

    /// Input: press facts that carry a hash, against an edited hash, against the approved hash, and with the
    /// switch off. Expected: the press decision gives the same answer as the rule in each case. Why: where a
    /// hash is present the press decision adds nothing to the rule, so the two never disagree on a hashed file.
    @Test("with a hash, the press decision gives the same answer as the rule")
    func withAHashThePressDecisionMatchesTheRule() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let edited = ScriptFixtures.facts(contentHash: ScriptFixtures.otherHash)
        let unchanged = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        let press = { (facts: ScriptFileFacts, enabled: Bool) in
            ScriptRule.pressState(
                path: ScriptFixtures.scriptPath, facts: facts, approvals: approvals, enabled: enabled)
        }
        #expect(press(edited, true) == .changed, "an edited hash is changed")
        #expect(press(unchanged, true) == .runnable, "the approved hash runs")
        #expect(press(unchanged, false) == .off, "the switch off stops the press")
        #expect(press(edited, true) == ScriptFixtures.state(edited, approvals: approvals))
        #expect(press(unchanged, true) == ScriptFixtures.state(unchanged, approvals: approvals))
    }
}
