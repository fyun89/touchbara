import Foundation
import IOKit.pwr_mgt

/// Keeps the display awake with an IOPMAssertion (PreventUserIdleDisplaySleep). Turning it on creates the assertion,
/// turning it off releases it. The kernel also drops it when this process exits.
public final class KeepAwakeControl {
    private var assertionID: IOPMAssertionID = 0

    public init() {}

    /// Whether this process holds the assertion.
    public var isOn: Bool {
        assertionID != 0
    }

    public func set(_ on: Bool) throws {
        if on {
            try enable()
        } else {
            disable()
        }
    }

    deinit {
        disable()
    }

    private func enable() throws {
        guard assertionID == 0 else { return }
        var id: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Touchbara keeps the display awake" as CFString,
            &id)
        guard status == kIOReturnSuccess else {
            throw SystemError.failed("Keeping the display awake")
        }
        assertionID = id
    }

    private func disable() {
        guard assertionID != 0 else { return }
        _ = IOPMAssertionRelease(assertionID)
        assertionID = 0
    }
}
