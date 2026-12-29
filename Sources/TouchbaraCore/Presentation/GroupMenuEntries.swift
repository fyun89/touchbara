import Foundation

/// One group row of the status menu, as data. The app turns it into an `NSMenuItem`: the title, the icon,
/// the key equivalent, the check mark and whether the row can be chosen at all.
public struct GroupMenuEntry: Equatable, Sendable {
    /// The id of the group the row selects.
    public let id: GroupID
    /// The group's name.
    public let title: String
    /// `GroupIcon.candidates(for: group.symbol)`.
    public let symbolCandidates: [String]
    /// "1" to "9" by position in the list; "" from the tenth group on.
    public let keyEquivalent: String
    /// True when the group is the selected one.
    public let isChecked: Bool
    /// False while editing, when the group changes only in the edit popup.
    public let isEnabled: Bool

    /// Creates one row from its parts.
    public init(
        id: GroupID, title: String, symbolCandidates: [String], keyEquivalent: String, isChecked: Bool,
        isEnabled: Bool
    ) {
        self.id = id
        self.title = title
        self.symbolCandidates = symbolCandidates
        self.keyEquivalent = keyEquivalent
        self.isChecked = isChecked
        self.isEnabled = isEnabled
    }
}

/// The group rows of the status menu, in config order.
public enum GroupMenuEntries {
    /// The rows of `groups`, in the order the config keeps them. The group `selected` is checked, and a
    /// `selected` id that no group has checks nothing. Every row is disabled while `editing`, and the key
    /// equivalent stops at the last group with a Command key (`GroupLimits.commandKeyRange`).
    public static func make(groups: [BarGroup], selected: GroupID, editing: Bool) -> [GroupMenuEntry] {
        groups.enumerated().map { position, group in
            GroupMenuEntry(
                id: group.id, title: group.name, symbolCandidates: GroupIcon.candidates(for: group.symbol),
                keyEquivalent: key(position), isChecked: group.id == selected, isEnabled: !editing)
        }
    }

    /// The key equivalent of the group at `position`: its number in the list, or "" past the last group with a
    /// Command key.
    private static func key(_ position: Int) -> String {
        position < GroupLimits.commandKeyRange.upperBound ? String(position + 1) : ""
    }
}
