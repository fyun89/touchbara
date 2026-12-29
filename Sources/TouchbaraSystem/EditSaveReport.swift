import Foundation
import TouchbaraCore

/// What edit mode does after a save. Pure. A draft that went beside the config file leaves edit mode and says where the
/// changes are. A failed save on Done or Save keeps edit mode open with the reason. On quit or a full screen window it
/// cannot wait, so it leaves and keeps the reason as its note.
public enum EditSaveReport: Equatable, Sendable {
    /// Edit mode ends. `note` says where the changes went when they did not go into the config file, or is nil.
    case leave(note: String?)
    /// Edit mode stays open, and `message` says why the save failed.
    case stay(message: String)

    /// The report for `outcome`. `stayOnFailure` is true for Done and Save, where the user can fix the problem and try
    /// again, and false for quit and a full screen window.
    public static func after(_ outcome: EditSaveOutcome, fileURL: URL, stayOnFailure: Bool) -> EditSaveReport
    {
        switch outcome {
        case .unchanged, .written:
            return .leave(note: nil)
        case .draftWritten(let reason, let draft):
            return .leave(note: draftNote(reason, draft: draft, fileURL: fileURL))
        case .failed(let message):
            return stayOnFailure ? .stay(message: message) : .leave(note: message)
        }
    }

    /// Names the reason and the draft file that Core wrote, in the words the menu shows.
    private static func draftNote(_ reason: DraftReason, draft: URL, fileURL: URL) -> String {
        let name = fileURL.lastPathComponent
        let why: String
        switch reason {
        case .fileChanged:
            why = "\(name) changed on disk after Edit Bar started"
        case .writeFailed:
            why = "\(name) could not be written"
        case .readFailed:
            why = "\(name) could not be read"
        }
        return "\(why). Your changes are in \(draft.lastPathComponent), and \(name) was not changed."
    }
}
