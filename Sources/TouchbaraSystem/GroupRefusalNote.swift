import TouchbaraCore

/// The short note the Functions tab shows when a group edit is refused. Pure, so one reason gives one note, and every
/// refusal has a note, so a refused group edit always says why it did not happen. The two name notes are the name
/// field's own (`GroupNaming`), and the full-list and last-group notes are the group controls' (`GroupControls`), so
/// each sentence has one home.
public enum GroupRefusalNote {
    /// The note for `reason`.
    public static func text(for reason: GroupRefusal) -> String {
        switch reason {
        case .tooManyGroups:
            GroupControls.fullListNote
        case .lastGroup:
            GroupControls.lastGroupNote
        case .nameEmpty, .nameTaken:
            GroupNaming.invalidNameNote
        case .nameTooLong:
            GroupNaming.tooLongNote
        case .alreadyPresent:
            "That group is already on the bar."
        case .appTabLocked:
            EditRefusalNote.text(for: .appTabLocked)
        case .unknownGroup, .notPrebuilt, .invalidIndex:
            "That group can't be changed. Try again."
        }
    }

    /// The note for a refused restore of the prebuilt group `id`. A name another group already uses reads with the
    /// name of the group the restore would put back, as the restore menu's tooltip reads, since the typed-name note
    /// would not say which group clashes. Every other reason reads as `text(for:)`.
    public static func restoreText(for reason: GroupRefusal, restoring id: GroupID) -> String {
        guard reason == .nameTaken, let group = PrebuiltGroups.group(id) else { return text(for: reason) }
        return GroupControls.restoreTakenNote(name: group.name)
    }
}
