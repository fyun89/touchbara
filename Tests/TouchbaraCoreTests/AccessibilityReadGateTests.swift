import Foundation
import Testing

@testable import TouchbaraCore

/// A clock the test moves by hand, in seconds. Times are offsets from an arbitrary start, so no calendar date is involved.
private final class ManualClock {
    var seconds: TimeInterval = 1_000
}

@Suite("Accessibility read gate: reads of an app pause for 5 seconds after one of its reads timed out")
struct AccessibilityReadGateTests {
    /// A gate that reads the time from the test's clock.
    fileprivate static func gate(_ clock: ManualClock) -> AccessibilityReadGate {
        AccessibilityReadGate(now: { clock.seconds })
    }

    @Test("an app with no timeout on record can be read")
    func appWithoutTimeoutCanBeRead() {
        // Input: a new gate with no timeout recorded, for app 500. Expected: reads are allowed.
        let clock = ManualClock()
        #expect(AccessibilityReadGateTests.gate(clock).allowsRead(of: 500))
    }

    @Test("after a timeout, reads of that app are paused")
    func timeoutPausesReadsOfThatApp() {
        // Input: app 500 times out at second 1000, and the check is one second later. Expected: reads are paused.
        let clock = ManualClock()
        let gate = AccessibilityReadGateTests.gate(clock)
        gate.recordTimeout(of: 500)
        clock.seconds += 1
        #expect(!gate.allowsRead(of: 500))
    }

    @Test("the pause lasts 5 seconds, and reads resume at the fifth second")
    func pauseEndsAfterFiveSeconds() {
        // Input: app 500 times out at second 1000. Expected: reads are still paused at 1004.9 seconds and allowed at 1005.
        let clock = ManualClock()
        let gate = AccessibilityReadGateTests.gate(clock)
        gate.recordTimeout(of: 500)
        clock.seconds = 1_004.9
        #expect(!gate.allowsRead(of: 500))
        clock.seconds = 1_005
        #expect(gate.allowsRead(of: 500))
    }

    @Test("a timeout for one app does not pause reads of another app")
    func timeoutIsPerApp() {
        // Input: app 500 times out, and app 600 is checked straight after. Expected: reads of app 600 are allowed.
        let clock = ManualClock()
        let gate = AccessibilityReadGateTests.gate(clock)
        gate.recordTimeout(of: 500)
        #expect(gate.allowsRead(of: 600))
    }

    @Test("a second timeout restarts the pause from its own time")
    func repeatedTimeoutRestartsThePause() {
        // Input: app 500 times out at second 1000 and again at second 1003. Expected: reads are paused at 1007.9 seconds
        // and allowed at 1008.
        let clock = ManualClock()
        let gate = AccessibilityReadGateTests.gate(clock)
        gate.recordTimeout(of: 500)
        clock.seconds = 1_003
        gate.recordTimeout(of: 500)
        clock.seconds = 1_007.9
        #expect(!gate.allowsRead(of: 500))
        clock.seconds = 1_008
        #expect(gate.allowsRead(of: 500))
    }

    @Test("the pause is 5 seconds long")
    func pauseIsFiveSeconds() {
        // Input: none. Expected: the documented pause length is 5 seconds.
        #expect(AccessibilityReadGate.pauseDuration == 5)
    }
}
