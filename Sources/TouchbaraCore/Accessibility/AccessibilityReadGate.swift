import Foundation

/// Pauses Accessibility reads of an app for a few seconds after one of its reads timed out, so that a hung app costs one
/// timeout instead of one per timer tick. The clock is injected: production passes the system uptime, and tests pass a clock
/// they move by hand.
public final class AccessibilityReadGate {
    /// How long reads of an app stay paused after one of its reads timed out, in seconds.
    public static let pauseDuration: TimeInterval = 5

    private let now: () -> TimeInterval
    /// The time at which each app's pause ends, keyed by process id.
    private var pausedUntil: [pid_t: TimeInterval] = [:]

    /// `now` gives the current time in seconds, on a clock that only moves forward.
    public init(now: @escaping () -> TimeInterval) {
        self.now = now
    }

    /// True when reads of the app `processID` may go ahead: none of its reads timed out less than `pauseDuration` seconds ago.
    public func allowsRead(of processID: pid_t) -> Bool {
        guard let until = pausedUntil[processID] else { return true }
        return now() >= until
    }

    /// Records a timed-out read of the app `processID`, which pauses its reads for `pauseDuration` seconds from now.
    public func recordTimeout(of processID: pid_t) {
        pausedUntil[processID] = now() + Self.pauseDuration
    }
}
