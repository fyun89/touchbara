import TouchbaraCore

/// The layout the bar takes over when edit mode ends. Pure. The draft is taken only when the file now holds it: written,
/// or unchanged. Every other exit (no save, a draft beside the file, a failed save) gives the bar the layout the file held
/// when edit mode started, so the bar matches the file.
public enum EditHandOver {
    public static func layout(
        after outcome: EditSaveOutcome?, draft: ConfigDocument, entry: ConfigDocument
    ) -> ConfigDocument {
        switch outcome {
        case .written?, .unchanged?:
            return draft
        case .draftWritten?, .failed?, nil:
            return entry
        }
    }
}
