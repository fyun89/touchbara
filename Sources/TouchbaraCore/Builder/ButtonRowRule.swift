/// What the Edit... button and the right-click entries of a Functions row say about the row a list has
/// selected.
public struct ButtonRowAnswer: Equatable, Sendable {
    /// True when Edit... is enabled.
    public let canEdit: Bool
    /// The tooltip of Edit..., or nil when no words stand.
    public let editTooltip: String?
    /// True when the right-click menu of the row carries Edit Button... and Delete Button..., behind a separator.
    public let showsEntries: Bool
}

/// The row of a Functions list that the builder's controls act on. Pure: the selected row is read from the session,
/// and the answer is decided here, so the button and the menu follow one rule.
public enum ButtonRowRule {
    /// The item the selected row of `list` stands for: the Displayed item at `index` of the shown group, or the Hidden
    /// entry at `index` of the inventory. Nil for no selection, for the pinned group switch row (which is past the
    /// items), and for an index the list does not hold.
    public static func selectedItem(
        in list: FunctionsDropList, index: Int?, session: EditSession
    ) -> BarItem? {
        guard let index, index >= 0 else {
            return nil
        }
        switch list {
        case .displayed:
            return session.items.indices.contains(index) ? session.items[index] : nil
        case .hidden:
            return session.inventory.indices.contains(index) ? session.inventory[index] : nil
        }
    }

    /// The answer for `item`, the item of the selected row (nil when no row is selected). `isReadOnly` says the lists
    /// are read-only, because Edit Bar holds the file or the config cannot be used.
    public static func answer(for item: BarItem?, isReadOnly: Bool) -> ButtonRowAnswer {
        guard let item else {
            return ButtonRowAnswer(canEdit: false, editTooltip: nil, showsEntries: false)
        }
        let canEdit = isOpenable(item) && !isReadOnly
        return ButtonRowAnswer(
            canEdit: canEdit, editTooltip: tooltip(for: item, isReadOnly: isReadOnly), showsEntries: canEdit)
    }

    /// True when the sheet can show `item`: the builder may change it, and its kind is one the Type pop-up
    /// lists in this build. Run Script is one of them, so a Run Script button of a config opens in the
    /// sheet too.
    private static func isOpenable(_ item: BarItem) -> Bool {
        guard ButtonEditability.isEditable(item), let draft = ButtonDraft(editing: item) else { return false }
        return ButtonSheetState.kinds.contains(draft.type)
    }

    /// The tooltip of Edit... for `item`: the built-in words for a built-in or an app preset (which the app owns), the
    /// config.json words for any other item the sheet cannot show, and otherwise the title, or nothing while the lists
    /// are read-only.
    private static func tooltip(for item: BarItem, isReadOnly: Bool) -> String? {
        if EditRules.isBuiltIn(item) || item.id.hasPrefix("app.") {
            return ButtonSheetWords.builtInTooltip
        }
        guard isOpenable(item) else {
            return ButtonSheetWords.configOnlyTooltip
        }
        guard !isReadOnly else {
            return nil
        }
        return ButtonSheetWords.editTooltip(title: item.title.isEmpty ? item.id : item.title)
    }
}
