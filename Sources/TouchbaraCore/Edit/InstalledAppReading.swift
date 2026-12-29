import Foundation

/// The state of the reading of the Applications folders, as the Hidden list needs it. The
/// caller keeps the state and passes the clock, so the rule is tested without a timer or a window.
public enum InstalledAppReading: Equatable, Sendable {
    /// The reading started at `startedAt`, in seconds on the clock the caller passes as `now` to `status`.
    case inProgress(startedAt: TimeInterval)
    /// The reading ended. `allFoldersUnreadable` is true when no folder could be read.
    case finished(allFoldersUnreadable: Bool)

    /// How long a reading may take before "Finding apps…" is shown, in seconds.
    public static let findingDelay: TimeInterval = 0.5

    /// The state of the Apps part at `now`. A reading still going after `findingDelay` seconds is `.finding`, a
    /// finished reading with no folder it could read is `.unreadable`, and everything else is `.ready`, including the
    /// time before the delay ends and the time before any reading has started.
    public static func status(of reading: InstalledAppReading?, now: TimeInterval) -> HiddenAppsStatus {
        switch reading {
        case nil:
            return .ready
        case .inProgress(let startedAt)?:
            return now - startedAt >= findingDelay ? .finding : .ready
        case .finished(let allFoldersUnreadable)?:
            return allFoldersUnreadable ? .unreadable : .ready
        }
    }

    /// Whether a reading is still going, which keeps "No matches" back until it ends. A reading
    /// that has not begun, and one that has finished, are not running.
    public static func isRunning(_ reading: InstalledAppReading?) -> Bool {
        if case .inProgress? = reading {
            return true
        }
        return false
    }
}
