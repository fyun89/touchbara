import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The `steps` action through `SystemActionBridge`. A macro runs only from a bar button, so the bridge refuses the
/// action before it asks for the Accessibility permission or types anything. The spy records both calls, so the test
/// shows that neither one ran, and no test types into any app.
@Suite("steps through the bridge")
struct SystemActionBridgeStepsTests {
    /// Input: a trusted bridge and the steps action of one wait step of 300 milliseconds. Expected: `perform` throws
    /// `SystemError.refused` with the text "Macros run only from the bar", and the spy records no permission check and
    /// no typed text. Why: no other caller of the bridge may run a macro, so the refusal comes before any step of the
    /// bridge runs, the permission check included.
    @Test("a trusted bridge refuses a steps action before the permission check or any typing")
    func trustedBridgeRefusesSteps() throws {
        let spy = StepsBridgeSpy()
        let bridge = SystemActionBridge(isTrusted: spy.checkTrust, typeText: spy.type)
        do {
            try bridge.perform(.steps([.wait(milliseconds: 300)]))
            Issue.record("the bridge accepted a steps action")
        } catch let error as SystemError {
            guard case .refused(let reason) = error else {
                Issue.record("perform threw \(error), which is not SystemError.refused")
                return
            }
            #expect(reason == "Macros run only from the bar")
        } catch {
            Issue.record("perform threw \(error), which is not a SystemError")
        }
        #expect(spy.trustChecks == 0)
        #expect(spy.typed.isEmpty)
    }
}

/// The two steps of the bridge, as spies in these tests: each records its call and does nothing else, so no
/// permission is asked for and no text is typed.
private final class StepsBridgeSpy {
    /// How many times the bridge asked for the Accessibility permission.
    private(set) var trustChecks = 0
    /// The texts the bridge asked to type, in the order it asked.
    private(set) var typed: [String] = []

    /// Records the permission check and reports the permission as granted.
    func checkTrust() -> Bool {
        trustChecks += 1
        return true
    }

    /// Records the text the bridge asked to type.
    func type(_ text: String) {
        typed.append(text)
    }
}
