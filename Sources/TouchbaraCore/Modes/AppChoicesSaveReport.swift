/// What the apps list does with the answer of the owner after Save: whether the save finished, and the one plain
/// line it shows under the list. Pure.
///
/// A written or an unchanged save finished and says nothing. A refused save did not finish, and its line is the
/// reason the owner gave, or a plain line of its own when that reason is empty. A save the owner keeps in memory
/// did not finish either: its line says the file was not changed and that the new views last until the app quits.
/// A quit or a leave that asked about the list stops on a save that did not finish, so the user reads the line
/// before the app can end.
public struct AppChoicesSaveReport: Equatable, Sendable {
    /// Whether the save finished without leaving a stop of its own. An unchanged save does not clear a stop that an
    /// earlier save left (see `AppChoicesLastSave`), since it wrote nothing.
    public let finished: Bool
    /// Whether the save wrote the changes to the file, so the file holds them now. Only a written save does: an
    /// unchanged save wrote nothing, and a refused or a held save never reached the file.
    public let wroteFile: Bool
    /// The line under the list when the save did not finish, or nil when it did.
    public let line: String?

    /// The report of what Save did, read from the answer of the owner.
    ///
    /// - Parameter outcome: what the owner did with the batch of changes.
    public init(outcome: ConfigUpdateOutcome) {
        switch outcome {
        case .written:
            finished = true
            wroteFile = true
            line = nil
        case .unchanged:
            finished = true
            wroteFile = false
            line = nil
        case .refused(let message):
            finished = false
            wroteFile = false
            line = message.isEmpty ? Self.refusedFallback : message
        case .heldInMemory(let reason):
            finished = false
            wroteFile = false
            line = ConfigHoldWords.heldLine(reason, subject: Self.subject, ending: Self.heldEnding)
        }
    }

    /// The line of a refused save whose refusal gives no reason of its own.
    private static let refusedFallback = "The apps list changes could not be saved."
    /// What the list changes, as the words of a held line name it.
    private static let subject = "the apps list"
    /// The ending of the line of a held change: the new views last until the app quits.
    private static let heldEnding = "The new views are used until you quit."
}
