import TouchbaraCore

/// The notice a save raises when it did not reach config.json: a write that failed, or a draft written in its
/// place. A save that wrote the file, or had nothing to write, raises none. Edit Bar and the Functions tab raise the
/// notice through this one rule, so the words and the cases stay the same in both.
/// Pure.
public enum EditSaveNotice {
    /// The notice for `outcome`, or nil when the save raises none.
    public static func issue(for outcome: EditSaveOutcome) -> ConfigIssue? {
        switch outcome {
        case .failed:
            return .failedWrite(reason: "the changes could not be written")
        case .draftWritten(let reason, let draft):
            return .savedToDraft(reason, draftName: draft.lastPathComponent)
        case .unchanged, .written:
            return nil
        }
    }
}
