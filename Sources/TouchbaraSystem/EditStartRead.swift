import Foundation
import TouchbaraCore

/// The read an edit starts from, which Edit Bar and the Functions tab share: the config the file
/// holds when the file can be used, the config in memory when there is no file, and no edit when the
/// file cannot be used. A file found unusable while the app runs raises the notice that says Edit Bar
/// stays off.
/// Pure: the reading is `EditConfigEntry.report`, the one reader Core has.
public enum EditStartRead: Equatable, Sendable {
    /// The edit starts on `config`. `entryData` holds the bytes of the file it read, which a save checks against, or
    /// nil when there was no file.
    case started(config: ConfigDocument, entryData: Data?)
    /// No edit starts. `note` says why. `issue` is the notice to raise, already the one for a problem found while the
    /// app runs, or nil when there is nothing to raise.
    case refused(note: String, issue: ConfigIssue?)

    /// Reads `fileURL` through `access` the way an edit starts. A missing file starts the edit on `inMemory`.
    public static func read(
        fileURL: URL, access: any ConfigFileAccess, inMemory: ConfigDocument
    ) -> EditStartRead {
        let report = EditConfigEntry.report(fileURL: fileURL, access: access)
        switch report.entry {
        case .invalid(let note):
            return .refused(note: note, issue: report.issue?.foundWhileRunning)
        case .missing:
            return .started(config: inMemory, entryData: nil)
        case .loaded(let document, let data):
            return .started(config: document, entryData: data)
        case .loadedWithWarnings(let parsed, let data):
            // A file with warnings is usable, so the edit starts on it with each bad value at its default.
            return .started(config: parsed.config, entryData: data)
        }
    }
}
