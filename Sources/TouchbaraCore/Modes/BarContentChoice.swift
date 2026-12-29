/// What the bar shows: the draft of the group in the popup while the bar is edited, the items of the
/// group on screen otherwise, and nothing when the config has no group with that id. Pure: it reads the
/// draft, the visible group and the config document only, so that the bar and the menu make the same
/// choice.
public enum BarContentChoice: Equatable, Sendable {
    /// The bar is edited: `items` is the draft of the group the popup edits, which the bar draws under
    /// the edit overlays.
    case draft([BarItem])
    /// The bar is not edited: `items` are the items of the group on screen.
    case groupItems([BarItem])
    /// The config has no group with `id`, so the bar shows no items. `id` names the group that is
    /// missing.
    case missingGroup(GroupID)

    /// The items to show: the draft while the bar is edited, the items of the group on screen
    /// otherwise, and none when the group is missing.
    public var items: [BarItem] {
        switch self {
        case .draft(let shown), .groupItems(let shown):
            return shown
        case .missingGroup:
            return []
        }
    }

    /// Chooses what the bar shows. While the bar is edited the draft is shown and the config is not
    /// read at all. Otherwise the items of `group` in `document`, or `.missingGroup` when the document
    /// has no group with that id.
    public static func choose(
        isEditing: Bool, draft: [BarItem], group: GroupID, in document: ConfigDocument
    ) -> BarContentChoice {
        guard !isEditing else { return .draft(draft) }
        guard let shown = document.items(for: group) else { return .missingGroup(group) }
        return .groupItems(shown)
    }
}
