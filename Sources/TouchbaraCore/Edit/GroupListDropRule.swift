/// The index a row takes once it has lifted out of its list. A row dropped below its own place lands one place
/// earlier, because it lifts out first, and a row dropped above a row higher up lands where that row stands. The
/// Displayed move rule (`FunctionsDropRule`) and the group list rule (`GroupListDropRule`) both count a place this
/// way, so the two cannot count it differently.
enum ReorderPlace {
    /// The index the row at `source` ends up at when it is dropped above row `row`, where `row` counts the rows of
    /// the list before the drop, from 0 for the top to the row count for the end.
    static func finalIndex(moving source: Int, droppedAbove row: Int) -> Int {
        source < row ? row - 1 : row
    }
}

/// What a drop of a group row above a row of the group list asks for: the index the group ends up at among all
/// groups, or nothing when the drop leaves the groups as they stand. The list reads this one answer for both the
/// drop line and the drop, and `EditSession.moveGroup` takes the index as it is given.
public enum GroupListDropRule {
    /// The index the group at `source` ends up at when it is dropped above row `row` of a list of `count` groups,
    /// or nil when the drop changes nothing or an input lies outside the list. `row` runs from 0 for the top to
    /// `count` for the end of the list, the rows NSTableView proposes for a drop above a row. The index lies in
    /// 0 to `count - 1`, the places `EditSession.moveGroup` accepts.
    public static func place(moving source: Int, droppedAbove row: Int, count: Int) -> Int? {
        guard source >= 0, source < count, row >= 0, row <= count else { return nil }
        let place = ReorderPlace.finalIndex(moving: source, droppedAbove: row)
        guard place != source else { return nil }
        return place
    }
}
