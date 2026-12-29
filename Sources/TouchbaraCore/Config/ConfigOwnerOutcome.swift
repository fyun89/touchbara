/// Why a change is kept in memory and not written.
public enum ConfigHoldReason: Equatable, Sendable {
    /// The launch flow blocked the file for the run. Nothing is read or written.
    case blocked(message: String)
    /// The file could not be used when the app started: its reason. Nothing is read or written.
    case fileUnusable(message: String)
    /// The file loaded with warnings that a write would overwrite or drop (a bad hand-edited value, a key
    /// inside a group).
    case fileHasWarnings
    /// The file is not what the owner last saw: another hand changed it, so it is never written over.
    case fileChanged
    /// The file could not be read just now. `message` says why.
    case unreadable(message: String)
    /// The file could not be written just now. `message` says why. The file is as it was.
    case writeFailed(message: String)
}

/// What `ConfigOwner.update` did with a change.
public enum ConfigUpdateOutcome: Equatable, Sendable {
    /// The change left the document as it was. Nothing was read or written.
    case unchanged
    /// The change is in the document and the file holds it.
    case written
    /// The change is in the document in memory only, for the reason.
    case heldInMemory(ConfigHoldReason)
    /// The changed document would break a rule or hold a value the reader warns about, so the change was
    /// dropped and the document is as it was. `message` is the plain reason.
    case refused(message: String)
}

extension ConfigUpdateOutcome {
    /// Whether the change is in the document the run uses, so a caller adopts it into the running config.
    /// The file may or may not hold the change: `.written` is in the document and the file holds it, while
    /// `.heldInMemory` is in the document in memory for this run only, whatever the reason. An `.unchanged`
    /// change was already in the document, so no new value arrived, and a `.refused` change was dropped, so
    /// neither reached the run.
    ///
    /// Every case is named and there is no `default`, so a case added later has to say whether it reached
    /// the run.
    public var reachedRun: Bool {
        switch self {
        case .written, .heldInMemory:
            return true
        case .unchanged, .refused:
            return false
        }
    }
}
