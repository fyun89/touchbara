import Foundation
import Testing

@testable import TouchbaraCore

/// A press starts a run only for a runnable script whose button has no run active.
@Suite("Starting a run from a press")
struct ScriptRulePressTests {
    /// Input: a runnable script with no run active, then the same press while a run is active (a double
    /// press). Expected: the first press may start a run and the second may not. Why: a press while the script
    /// still runs starts nothing.
    @Test("a runnable script starts when idle, and a second press while it runs starts nothing")
    func doublePressStartsOnlyOnce() {
        #expect(ScriptRule.canStart(.runnable, runIsActive: false))
        #expect(ScriptRule.canStart(.runnable, runIsActive: true) == false)
    }

    /// Input: every state other than runnable, with no run active (control: runnable). Expected: the control
    /// may start and no other state may. Why: a press never starts a script that is off, missing, unapproved,
    /// changed or refused in any other way.
    @Test("no state other than runnable starts a run, even when idle")
    func onlyRunnableStarts() {
        #expect(ScriptRule.canStart(.runnable, runIsActive: false), "the control must start")
        for state in ScriptState.allCases where state != .runnable {
            #expect(ScriptRule.canStart(state, runIsActive: false) == false, "\(state) must not start")
        }
    }
}
