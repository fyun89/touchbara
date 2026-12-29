/// Which controls of the Functions tab are enabled, read from the two lists, the row each list holds
/// selected, and the state of the draft. A row command needs the row it acts on, so it needs a selected
/// row that is not the pinned group switch row; Reset is there for any draft at all; Save and Revert
/// follow the draft alone; and the "Selected item" row shows for a movable Displayed row only. A
/// read-only draft, which an active Edit Bar or an invalid file makes, offers none of them. The tab
/// answers here instead of the view, so the view draws the state it is given and holds no rule of its
/// own, and the same rules hold in tests.
public struct FunctionsActions: Equatable, Sendable {
    /// True when a Displayed row is selected and it is not the pinned group switch row, since Hide takes
    /// the item that row stands for out of the bar and the switch is not an item.
    public let canHide: Bool
    /// True when a Hidden row is selected, the spacer rows, an installed app and an app button included, since every
    /// entry the popup offers can be placed on the shown group.
    public let canShow: Bool
    /// True when a Displayed row is selected, it is not the pinned row, and a row stands above it, since
    /// Move up needs a row to swap with.
    public let canMoveUp: Bool
    /// True when a Displayed row is selected, it is not the pinned row, and the row after it exists and is
    /// not pinned, since a row below the switch could not swap with it.
    public let canMoveDown: Bool
    /// True whenever the draft is not read-only, a model with no rows included, since Reset throws the
    /// whole draft away and needs no row and no change.
    public let canReset: Bool
    /// True when the draft differs from the file and the draft is not read-only, since Save writes the
    /// draft and follows the draft alone.
    public let canSave: Bool
    /// True when the draft differs from the file and the draft is not read-only, since Revert throws the
    /// draft away and follows the draft alone, exactly as Save does.
    public let canRevert: Bool
    /// True while exactly one movable Displayed row is selected: the "Selected item" row shows then.
    public let showsSelectedItemRow: Bool

    /// `displayedSelection` is the index of the selected row of `model.displayed`, `hiddenSelection` the
    /// index of the selected row of `model.hidden`; nil means no selection, and an index that is out of
    /// range counts as no selection. `installedSelected` is true when an installed app row of Hidden is
    /// selected: such a row is no entry of `model.hidden`, so the tab names it here and not by index.
    /// `appCommandSelected` is true for a selected app button row of Hidden, which the tab names the same way.
    public init(
        model: FunctionsListModel, displayedSelection: Int?, hiddenSelection: Int?, isDirty: Bool,
        isReadOnly: Bool, installedSelected: Bool = false, appCommandSelected: Bool = false
    ) {
        // A read-only draft offers no edit at all, so the tab is off whatever the selections and the
        // draft say, Reset and the draft commands included.
        guard !isReadOnly else {
            canHide = false
            canShow = false
            canMoveUp = false
            canMoveDown = false
            canReset = false
            canSave = false
            canRevert = false
            showsSelectedItemRow = false
            return
        }
        // Each list is validated on its own, so a stale index of one list cannot enable a command of the
        // other list, and a row a list does not hold counts as no selection.
        let displayedIndex = Self.selectedIndex(of: displayedSelection, in: model.displayed)
        let hiddenIndex = Self.selectedIndex(of: hiddenSelection, in: model.hidden)
        // The pinned group switch row stands last in Displayed and is not an item, so no row command acts
        // on it; the row after a selected row may be that switch, which nothing may move onto.
        let selected = displayedIndex.map { model.displayed[$0] }
        let isMovable = selected?.isPinned == false
        canHide = isMovable
        canShow = hiddenIndex != nil || installedSelected || appCommandSelected
        canMoveUp = isMovable && (displayedIndex ?? 0) > 0
        canMoveDown = Self.canMoveDown(from: displayedIndex, in: model.displayed, isMovable: isMovable)
        canReset = true
        canSave = isDirty
        canRevert = isDirty
        showsSelectedItemRow = isMovable
    }

    /// The index of the row a list holds selected, or nil when the index is nil, negative, or past the
    /// last row. The tab looks rows up by index, and an index the list does not hold counts as no
    /// selection, so no command has to refuse a lookup.
    private static func selectedIndex(of index: Int?, in rows: [FunctionsRow]) -> Int? {
        guard let index, index >= 0, index < rows.count else { return nil }
        return index
    }

    /// True when a movable Displayed row has a row after it that is itself not the pinned switch row: the
    /// switch stands last and is not an item, so nothing may move onto it, and the last real row can only
    /// move up.
    private static func canMoveDown(from index: Int?, in rows: [FunctionsRow], isMovable: Bool) -> Bool {
        guard isMovable, let index, index + 1 < rows.count else { return false }
        return !rows[index + 1].isPinned
    }
}
