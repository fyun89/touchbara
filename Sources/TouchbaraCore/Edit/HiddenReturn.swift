/// What Return in the Hidden search box does. Return places the selected match the way Show does,
/// and it never presses Save, so its answer is an id to place or nothing at all.
public enum HiddenReturn {
    /// The answer to Return.
    public enum Answer: Equatable, Sendable {
        /// Place the entry with this id, as a Show does.
        case show(id: String)
        /// Do nothing: the search box is blank, or no entry matches.
        case nothing
    }

    /// The answer for Return with `query` in the search box. While the box holds text, the selected match is placed.
    /// When the selection is nil or is not one of the matches, the first match in draw order is placed instead.
    /// - Parameters:
    ///   - query: the search text as typed.
    ///   - selected: the id of the selected entry, or nil.
    ///   - rows: the entries that match `query`, in draw order.
    public static func answer(query: String, selected: String?, rows: [HiddenRow]) -> Answer {
        guard !query.allSatisfy({ $0.isWhitespace }) else { return .nothing }
        if let selected, rows.contains(where: { $0.id == selected }) {
            return .show(id: selected)
        }
        guard let first = rows.first else { return .nothing }
        return .show(id: first.id)
    }
}
