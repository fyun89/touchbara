/// What the group controls of the Functions tab offer for the draft: which of the add, remove
/// and reset controls are enabled, the restore entries for the prebuilt groups the draft does
/// not hold, the sentences the controls show, and the question a removal asks. The controls read
/// the draft through `EditSession` and change nothing. A restore entry takes its reason from a copy of
/// the session, so the rule that refuses a restore stays in `EditSession.restoreGroup`.
public struct GroupControls: Equatable, Sendable {
    /// True when the add control may add a group: the tab is not read-only and the list holds
    /// fewer groups than `GroupLimits.countRange` allows.
    public let canAdd: Bool
    /// True when the remove control may take the shown group away: the tab is not read-only and
    /// the list holds more than one group.
    public let canRemove: Bool
    /// True when the reset control may run: the tab is not read-only.
    public let canReset: Bool
    /// The sentence the add control shows as its tooltip when the list is full, or nil.
    public let addTooltip: String?
    /// The sentence the remove control shows as its tooltip when the list holds one group, or nil.
    public let removeTooltip: String?
    /// The prebuilt groups the draft does not hold, in menu order. An entry whose restore would be
    /// refused is listed disabled, with the sentence that gives the reason.
    public let restorable: [RestorableGroup]
    /// "Reset Group" for a prebuilt group, which goes back to its default items, and for a copy of an app, which goes
    /// back to the view of that app. "Clear Group" for a user group, which is emptied (`EditSession.resetOrClear`).
    public let resetTitle: String
    /// The line the tab shows when the shown group holds no item, or nil.
    public let emptyGroupNote: String?

    /// The controls for the draft of `session`. Read-only, as the tab is while the Edit Bar is open,
    /// enables none of the controls. The tooltips, the title and the empty-group line do not depend
    /// on it.
    public init(session: EditSession, isReadOnly: Bool) {
        let isLast = !session.canRemoveGroup
        canAdd = !isReadOnly && session.canAddGroup
        canRemove = !isReadOnly && !isLast
        canReset = !isReadOnly
        addTooltip = session.canAddGroup ? nil : Self.fullListNote
        removeTooltip = isLast ? Self.lastGroupNote : nil
        restorable = Self.restorableEntries(in: session, isReadOnly: isReadOnly)
        resetTitle = session.clearResetsShownGroup ? "Reset Group" : "Clear Group"
        emptyGroupNote = session.items.isEmpty ? Self.emptyGroupLine : nil
    }

    /// The question a removal asks of a group that holds items:
    /// "Remove the group “<name>”? Its items move to Hidden." The sheet's buttons are Cancel (the
    /// default) and Remove (destructive).
    public static func removalQuestion(name: String) -> String {
        "Remove the group “\(name)”? Its items move to Hidden."
    }

    /// The tooltip of a full list, which the add control and a restore both show, and the note of a refused add.
    public static let fullListNote = "Up to \(GroupLimits.countRange.upperBound) groups."
    /// The tooltip of the remove control with one group left, since a config keeps at least one group. It is also
    /// the note of a refused removal of the last group.
    public static let lastGroupNote = "The bar needs at least one group."
    /// The line an empty group shows.
    private static let emptyGroupLine = "This group is empty. Drag items here from Hidden."

    /// The entries of the prebuilt groups the draft does not hold, in menu order. An entry is enabled
    /// when its restore would apply and the tab is not read-only. Otherwise it carries the sentence
    /// that gives the reason.
    private static func restorableEntries(in session: EditSession, isReadOnly: Bool) -> [RestorableGroup] {
        session.restorablePrebuiltGroups.map { group in
            let refusal = restoreRefusal(of: group.id, in: session)
            return RestorableGroup(
                group: group, isEnabled: !isReadOnly && refusal == nil,
                tooltip: refusal.flatMap { restoreNote(for: $0, name: group.name) })
        }
    }

    /// The refusal a restore of the group `id` would get from `session`, or nil when it would apply.
    /// The restore is asked of a copy, so the session stays as it is, and the rule that refuses a
    /// restore lives in one place.
    private static func restoreRefusal(of id: GroupID, in session: EditSession) -> GroupRefusal? {
        var copy = session
        guard case .refused(let refusal) = copy.restoreGroup(id) else { return nil }
        return refusal
    }

    /// The tooltip a refused restore shows. A missing prebuilt group can meet two refusals: a full
    /// list, and a name another group uses. The rest need a group the draft holds or an id no
    /// prebuilt group has, so they show none.
    private static func restoreNote(for refusal: GroupRefusal, name: String) -> String? {
        switch refusal {
        case .tooManyGroups:
            return fullListNote
        case .nameTaken:
            return restoreTakenNote(name: name)
        default:
            return nil
        }
    }

    /// The sentence a restore that another group's name blocks shows, in the name of the group it would put back. It
    /// is the tooltip of that restore in the menu, and the note the draft shows when the restore is tried.
    public static func restoreTakenNote(name: String) -> String {
        "A group named “\(name)” already exists."
    }
}

/// One prebuilt group the draft does not hold, as the restore menu lists it.
public struct RestorableGroup: Equatable, Sendable {
    /// The group a restore puts back, as it ships.
    public let group: BarGroup
    /// True when the restore may run now: the tab is not read-only, and the restore would apply.
    public let isEnabled: Bool
    /// The sentence that gives the reason the restore is disabled, or nil when it gives none.
    public let tooltip: String?
}

/// A command the group list makes from the keyboard: rename the group, remove it, or move it up or down.
public enum GroupListCommand: Equatable, Sendable {
    case rename
    case remove
    case moveUp
    case moveDown
}

/// Which command a key press makes in the group list, or nil when the key makes none. A plain arrow
/// is left to the table, so the group list answers only the keys below.
public enum GroupListKeyRule {
    /// Mac virtual key codes (HIToolbox Events.h).
    private static let returnKey: UInt16 = 36
    private static let keypadEnterKey: UInt16 = 76
    /// The key labelled Delete on a Mac keyboard, which deletes backwards.
    private static let deleteKey: UInt16 = 51
    private static let forwardDeleteKey: UInt16 = 117
    private static let downArrowKey: UInt16 = 125
    private static let upArrowKey: UInt16 = 126

    /// The command the key `keyCode` makes with the Command and Option keys held as given.
    /// Return, Enter, Delete and Forward Delete answer only when neither modifier is held, so a
    /// modified key cannot rename or remove by accident. Up and Down answer only when both are held.
    public static func command(keyCode: UInt16, command: Bool, option: Bool) -> GroupListCommand? {
        let isUnmodified = !command && !option
        let isMoveChord = command && option
        switch keyCode {
        case returnKey, keypadEnterKey:
            return isUnmodified ? .rename : nil
        case deleteKey, forwardDeleteKey:
            return isUnmodified ? .remove : nil
        case upArrowKey:
            return isMoveChord ? .moveUp : nil
        case downArrowKey:
            return isMoveChord ? .moveDown : nil
        default:
            return nil
        }
    }
}
