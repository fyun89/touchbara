import Foundation

/// One group row of the picker: the group the row switches to, the name it shows, the icon names to try for
/// its icon, and whether it is the group the bar shows now. The app turns a row into one tile of the picker
/// panel and marks the current tile; this is the data it draws them from.
public struct GroupPickerEntry: Equatable, Sendable {
    /// The id of the group the row switches to.
    public let id: GroupID
    /// The group's name, exactly as the file keeps it and never shortened.
    public let title: String
    /// `GroupIcon.candidates(for: group.symbol)`: the group's own icon first and the default icon behind it.
    public let symbolCandidates: [String]
    /// True when the row is the group the bar shows now. A `current` that is no group in the list marks no
    /// row, so at most one row of a list is marked.
    public let isCurrent: Bool

    /// Creates one row from its parts.
    public init(id: GroupID, title: String, symbolCandidates: [String], isCurrent: Bool) {
        self.id = id
        self.title = title
        self.symbolCandidates = symbolCandidates
        self.isCurrent = isCurrent
    }
}

/// The rules of the group picker: how long a hold opens it, whether it may open at all, the rows it offers
/// and when an open picker gives up. Pure: the caller passes the group count, what fn and the Edit Bar do
/// and the seconds it means, so the rules are tested without a panel, a press or a clock.
public enum GroupPicker {
    /// How long a press on the switch button has to be held to open the picker. A shorter press is a tap,
    /// which goes to the next group instead.
    public static let holdDuration: TimeInterval = 0.4
    /// How long an open picker stays on screen with no input at all before it closes on its own.
    public static let idleTimeout: TimeInterval = 5

    /// The fewest groups the picker needs to be worth opening: three. With two or fewer there is nothing to
    /// choose between, since fn already shows the group next, so the bar hides the picker.
    public static func isAvailable(groupCount: Int) -> Bool {
        groupCount >= 3
    }

    /// Whether a hold on the switch button opens the picker now: enough groups to choose between, fn not
    /// held and no editing. fn is showing the next group and the Edit Bar is taking the press, so either of
    /// them refuses on its own.
    public static func canOpen(groupCount: Int, isFnHeld: Bool, isEditing: Bool) -> Bool {
        isAvailable(groupCount: groupCount) && !isFnHeld && !isEditing
    }

    /// The rows of `groups`, one per group in the order the config keeps it, with the group `current`
    /// marked. A `current` no group holds, the app view and a group that left the list both, marks no row
    /// and keeps every row. No groups give no rows.
    public static func entries(groups: [BarGroup], current: GroupID) -> [GroupPickerEntry] {
        groups.map { group in
            GroupPickerEntry(
                id: group.id, title: group.name, symbolCandidates: GroupIcon.candidates(for: group.symbol),
                isCurrent: group.id == current)
        }
    }

    /// Whether an open picker has given up: the idle time has passed since `lastInput`, and the second of
    /// the limit itself is already expired. A `now` before `lastInput` gives a gap under zero and so never
    /// expires, which keeps a clock that went back or that started later from closing the picker by itself.
    public static func hasExpired(lastInput: TimeInterval, now: TimeInterval) -> Bool {
        now - lastInput >= idleTimeout
    }
}
