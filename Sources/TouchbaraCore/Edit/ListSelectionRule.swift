/// Where the selection of a Functions list goes when a button leaves it. Pure.
public enum ListSelectionRule {
    /// The index, in the list after the row `id` leaves, of the row that takes the selection, or nil when none remains.
    /// `rows` is the list before the delete, and `selected` is the index of the deleted row, which must hold `id`, else
    /// the answer is nil. The row that followed takes the selection, else the one before it. The pinned group switch
    /// row is no item, so it never takes the selection.
    public static func indexAfterRemoving(id: String, selected: Int, in rows: [FunctionsRow]) -> Int? {
        guard rows.indices.contains(selected), rows[selected].id == id else {
            return nil
        }
        let takesSelection = { (index: Int) -> Bool in rows[index].id != id && !rows[index].isPinned }
        if let following = rows.indices.first(where: { $0 > selected && takesSelection($0) }) {
            let removedBefore = rows[..<following].filter { $0.id == id }.count
            return following - removedBefore
        }
        return rows.indices.last(where: { $0 < selected && takesSelection($0) })
    }
}
