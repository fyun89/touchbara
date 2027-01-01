/// Wraps a `ConfigStartupAsker` and records whether the launch asked any question. The app reads the record to keep
/// the Dock offer off a launch that already showed the old-config question. Every answer is the wrapped asker's, and
/// every question is passed on with its arguments. Main thread only, as the asker is.
public final class ConfigStartupAskRecorder: ConfigStartupAsker {
    private let asker: any ConfigStartupAsker

    /// True once the launch has shown any question of the startup flow.
    public private(set) var askedAnyQuestion = false

    /// Wraps `asker`, which shows each question and gives its answer.
    public init(wrapping asker: any ConfigStartupAsker) {
        self.asker = asker
    }

    public func oldFileFound() -> OldFileFoundAnswer {
        askedAnyQuestion = true
        return asker.oldFileFound()
    }

    public func backupFailed(reason: String) -> BackupFailedAnswer {
        askedAnyQuestion = true
        return asker.backupFailed(reason: reason)
    }

    public func oldSettingsKept(reason: String, backupName: String) -> OldSettingsKeptAnswer {
        askedAnyQuestion = true
        return asker.oldSettingsKept(reason: reason, backupName: backupName)
    }

    public func confirmReplace() -> Bool {
        askedAnyQuestion = true
        return asker.confirmReplace()
    }
}
