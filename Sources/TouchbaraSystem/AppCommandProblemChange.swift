import TouchbaraCore

/// What one finished app command press does to the status menu's problem line: leave it, clear it, or show a failure.
public enum AppCommandProblemChange: Equatable, Sendable {
    /// The line stays as it is.
    case unchanged
    /// The line is removed, since the command ran.
    case cleared
    /// The line shows this text, such as "Herdr command failed".
    case failed(String)

    /// The line after this change, given the line that is showing now.
    public func problem(after current: String?) -> String? {
        switch self {
        case .unchanged:
            return current
        case .cleared:
            return nil
        case .failed(let text):
            return text
        }
    }
}

extension AppCommandOutcome {
    /// What this outcome does to the status menu's problem line, for the app named `app`. An ignored press changes
    /// nothing. A run that succeeded clears the line. A refused run and a failed run show "<App> command failed", so
    /// the user learns that the command did not run, and the tool's own output is never shown.
    public func problemChange(app: String) -> AppCommandProblemChange {
        switch self {
        case .ignored:
            return .unchanged
        case .succeeded:
            return .cleared
        case .refused, .failed:
            return .failed(SystemError.failed(AppCommandWords.commandName(app: app)).description)
        }
    }
}
