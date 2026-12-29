import Foundation

/// Where the app starts after the launch flow: the config, the menu message and note, and whether config.json may be
/// read or written for the rest of the run.
public struct ConfigStartup: Equatable, Sendable {
    /// The config the bar and the menu use.
    public let config: ConfigDocument
    /// The menu message that says why the file could not be used, or nil.
    public let message: String?
    /// The one-time note that the old settings were replaced by the new format, or nil.
    public let note: String?
    /// Whether config.json may be read or written for the rest of the run.
    public let access: ConfigFileAccessState
    /// The warnings of a usable file, for the menu and the notice. Empty for a file with no problem.
    public let warnings: [ConfigWarning]
    /// The notice for a file that is not used, or nil. It carries the plain reason only.
    public let issue: ConfigIssue?

    /// Creates the start state from its parts. `warnings` is empty unless the file has problems
    /// that were warned about, and `issue` is nil unless the file is not used.
    public init(
        config: ConfigDocument, message: String?, note: String?, access: ConfigFileAccessState,
        warnings: [ConfigWarning] = [], issue: ConfigIssue? = nil
    ) {
        self.config = config
        self.message = message
        self.note = note
        self.access = access
        self.warnings = warnings
        self.issue = issue
    }
}

/// What the launch flow ends with: the user chose Quit, or the app starts in a state.
public enum ConfigStartupOutcome: Equatable, Sendable {
    /// The user chose Quit. The app exits before it starts.
    case quit
    /// The app starts in this state.
    case started(ConfigStartup)
}

/// Walks the launch through the situations of a config file in the old format. The flow asks every question
/// through the asker, and carries out each answer on the file. A file that is not in the old format is never
/// asked about.
public enum ConfigStartupFlow {
    /// Loads the config, asks about an old-format file, and returns where the app starts. A Quit at the first
    /// question returns at once and calls nothing else on the store: nothing is renamed or written, and the
    /// next launch asks again.
    public static func run(store: ConfigStore, asker: any ConfigStartupAsker) -> ConfigStartupOutcome {
        let report = store.report()
        switch report.result {
        case .loaded(let config), .createdDefault(let config):
            return .started(ConfigStartup(config: config, message: nil, note: nil, access: .open))
        case .loadedWithWarnings(let parsed):
            return .started(
                ConfigStartup(
                    config: parsed.config, message: nil, note: nil, access: .open, warnings: parsed.warnings))
        case .invalid(let config, let message):
            return .started(
                ConfigStartup(config: config, message: message, note: nil, access: .open, issue: report.issue)
            )
        case .oldFileFound:
            switch asker.oldFileFound() {
            case .keepBackup:
                return setAside(store: store, asker: asker)
            case .quit:
                return .quit
            }
        }
    }

    /// After the warning, sets the old file aside.
    /// A file that is no longer in the old format is loaded again.
    private static func setAside(store: ConfigStore, asker: any ConfigStartupAsker) -> ConfigStartupOutcome {
        switch store.setAside() {
        case .setAside(let backup):
            let note = setAsideNote(backup)
            return .started(
                ConfigStartup(config: ConfigDocument.defaults, message: nil, note: note, access: .open))
        case .failed(let failure):
            return failed(failure, store: store, asker: asker)
        case .notApplicable:
            return run(store: store, asker: asker)
        }
    }

    /// A failed set-aside. When the old settings are kept at a backup, the file is not at its path. Otherwise
    /// the old file is still at its path and the user chooses.
    private static func failed(
        _ failure: OldFileFailure, store: ConfigStore, asker: any ConfigStartupAsker
    ) -> ConfigStartupOutcome {
        guard let backup = failure.oldSettingsAt else {
            return backupFailed(failure, store: store, asker: asker)
        }
        switch asker.oldSettingsKept(reason: failure.reason, backupName: backup.lastPathComponent) {
        case .continueWithNewSettings:
            return .started(blocked(failure))
        case .quit:
            return .quit
        }
    }

    /// The old file is at its path and could not be set aside. Replace goes through the confirmation.
    private static func backupFailed(
        _ failure: OldFileFailure, store: ConfigStore, asker: any ConfigStartupAsker
    ) -> ConfigStartupOutcome {
        switch asker.backupFailed(reason: failure.reason) {
        case .continueWithNewSettings:
            return .started(blocked(failure))
        case .replace:
            return replaceIfConfirmed(failure, store: store, asker: asker)
        case .quit:
            return .quit
        }
    }

    /// A confirmed Replace writes the defaults over the old file. Cancel returns to the question asked
    /// when the old file could not be set aside, with the same reason. A Replace that cannot write returns
    /// there with its own reason. A file that is no longer in the old format is loaded again.
    private static func replaceIfConfirmed(
        _ failure: OldFileFailure, store: ConfigStore, asker: any ConfigStartupAsker
    ) -> ConfigStartupOutcome {
        guard asker.confirmReplace() else {
            return backupFailed(failure, store: store, asker: asker)
        }
        switch store.replaceOldFile() {
        case .replaced:
            return .started(
                ConfigStartup(config: ConfigDocument.defaults, message: nil, note: nil, access: .open))
        case .notOldFormat:
            return run(store: store, asker: asker)
        case .failed(let replaceFailure):
            return failed(replaceFailure, store: store, asker: asker)
        }
    }

    /// The start state after a failure that the user continued past: the defaults, the reason in the menu, and
    /// config.json blocked for the rest of the run.
    private static func blocked(_ failure: OldFileFailure) -> ConfigStartup {
        ConfigStartup(
            config: ConfigDocument.defaults, message: failure.message, note: nil,
            access: .blocked(message: failure.message))
    }

    /// The one-time note after a set-aside. It names the backup that was made, which is not always config.v1.json.bak.
    private static func setAsideNote(_ backup: URL) -> String {
        "Config: the old settings file was replaced by the new format. It is kept as \(backup.lastPathComponent)."
    }
}
