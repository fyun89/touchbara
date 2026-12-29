/// The answer to the question asked when the old settings file was found at its path.
public enum OldFileFoundAnswer: Equatable, Sendable {
    /// Keep a backup of the old file and continue with the new defaults.
    case keepBackup
    /// Quit without starting. Nothing is renamed or written.
    case quit
}

/// The answer to the question asked when the old file is still at its path and could not be set aside.
public enum BackupFailedAnswer: Equatable, Sendable {
    /// Continue with the new settings in memory. config.json is blocked for the rest of this run.
    case continueWithNewSettings
    /// Replace the old file with the defaults, after the user confirms it.
    case replace
    /// Quit without starting.
    case quit
}

/// The answer to the question asked when the old settings are kept at a backup, and config.json is not at
/// its path.
public enum OldSettingsKeptAnswer: Equatable, Sendable {
    /// Continue with the new settings in memory. config.json is blocked for the rest of this run.
    case continueWithNewSettings
    /// Quit without starting.
    case quit
}

/// The questions that the launch asks about an old-format config file, and the answers the user gives.
/// The app shows each question and returns the answer. The flow carries out the answer on the file.
public protocol ConfigStartupAsker {
    /// The warning that the old settings are kept in a backup and the defaults are used. Keep goes on with
    /// the backup, and Quit leaves the old file as it is.
    func oldFileFound() -> OldFileFoundAnswer
    /// The old file could not be set aside and is still at its path. `reason` says why.
    func backupFailed(reason: String) -> BackupFailedAnswer
    /// The old file could not be put back, and the old settings are kept at `backupName`.
    /// Replace is not offered.
    func oldSettingsKept(reason: String, backupName: String) -> OldSettingsKeptAnswer
    /// Asks the user to confirm Replace. Returns true for Replace and false for Cancel.
    func confirmReplace() -> Bool
}
