/// A row a list draws that a selection can name: an item or an entry, which has a selectable id, or a heading or a
/// message, which has none. Both lists of the Functions tab draw such rows.
public protocol SelectableListRow {
    /// The id a selection on this row keeps, or nil when the row cannot be selected.
    var selectableID: String? { get }
}

/// The selection of the Hidden list. The selection is kept by entry id, so a rebuilt or
/// filtered list keeps the entry the user chose. Headings and the no-match row are never selected, since they are
/// no rows.
public enum HiddenSelection {
    /// The selected id when the drawn `rows` still hold it, or nil when they do not.
    public static func kept(_ selected: String?, in rows: [HiddenRow]) -> String? {
        guard let selected, rows.contains(where: { $0.id == selected }) else { return nil }
        return selected
    }

    /// The selected id when one of the drawn `rows` still holds it as its selectable id, or nil when none does. A
    /// heading or a message has no selectable id, so no selection can keep one. The pane applies this to
    /// both of its lists.
    public static func keptEntry<Row: SelectableListRow>(_ selected: String?, in rows: [Row]) -> String? {
        guard let selected, rows.contains(where: { $0.selectableID == selected }) else { return nil }
        return selected
    }

    /// The id to select after the entry `shown` leaves the drawn `rows`: the entry that followed it, else the one
    /// before it, else nil. `rows` is the list as it was drawn before the Show.
    public static func afterShowing(_ shown: String, in rows: [HiddenRow]) -> String? {
        guard let index = rows.firstIndex(where: { $0.id == shown }) else { return nil }
        if rows.indices.contains(index + 1) {
            return rows[index + 1].id
        }
        if rows.indices.contains(index - 1) {
            return rows[index - 1].id
        }
        return nil
    }
}
