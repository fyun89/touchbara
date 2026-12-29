import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The values a reader outside the accessor class has to hold: how long an Accessibility call waits, and
/// the read gate the accessor pauses reads through. No Accessibility call happens here: the gate is told
/// and asked by hand.
@Suite("Focused window accessor shared values")
struct FocusedWindowAccessorSharedTests {
    /// The process of the app that hung in these tests. No window of it is ever read.
    static let hungPID: pid_t = 4242

    @Test("the Accessibility messaging timeout is a quarter of a second")
    func messagingTimeoutIsQuarterOfASecond() {
        // Input: none, the constant is only read. Expected: a Float of 0.25 seconds. Why: every
        // reader of the frontmost app shares one accessor, so this one value decides how long a
        // hung app makes any read wait before the call fails, and code outside the class has to be
        // able to hold it.
        let timeout: Float = FocusedWindowAccessor.messagingTimeout
        #expect(timeout == 0.25)
    }

    @Test("an accessor hands back the gate it was built with")
    func accessorHandsBackTheGateItWasBuiltWith() {
        // Input: a gate on a clock that never moves, and an accessor built with that gate.
        // Expected: the very same gate object back. Why: one pause has to cover every reader of an
        // app, so all readers share one gate, and anything sharing that accessor has to reach it.
        let gate = AccessibilityReadGate(now: { 0 })
        let accessor = FocusedWindowAccessor(gate: gate)
        #expect(accessor.gate === gate)
    }

    @Test("the gate an accessor exposes is the one that pauses reads of an app")
    func exposedGatePausesReadsOfTheApp() {
        // Input: an accessor built with a gate on a clock that never moves, a timed-out read of
        // process 4242 recorded on the gate the accessor hands back, and that gate asked whether
        // process 4242 may be read. Expected: no read is allowed. Why: a read that times out has
        // to pause through the same gate the accessor reads with, and the clock never moves, so no
        // time passes and no app is read.
        let gate = AccessibilityReadGate(now: { 0 })
        let accessor = FocusedWindowAccessor(gate: gate)
        accessor.gate.recordTimeout(of: Self.hungPID)
        #expect(!accessor.gate.allowsRead(of: Self.hungPID))
    }
}
