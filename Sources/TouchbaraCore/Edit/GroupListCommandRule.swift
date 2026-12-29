/// The decisions the group list's commands take before the tab asks the draft for them: where a Move Up or
/// Move Down lands, and whether a committed name changes the group at all. The tab reads these answers and
/// changes nothing else.
public enum GroupListCommandRule {
    /// The index the group at `index` takes when `command` moves it among `count` groups, or nil when `command` is not
    /// a move or the move would leave the list. Move Up takes the place above and Move Down the place below. The first
    /// group does not move up and the last does not move down: nil there is no refusal, since the command does nothing
    /// and shows nothing.
    public static func moveTarget(_ command: GroupListCommand, from index: Int, count: Int) -> Int? {
        guard index >= 0, index < count else { return nil }
        let target: Int
        switch command {
        case .moveUp:
            target = index - 1
        case .moveDown:
            target = index + 1
        case .rename, .remove:
            return nil
        }
        return (0..<count).contains(target) ? target : nil
    }

    /// True when a name committed for a group now called `current` changes the group. An unchanged name is no change:
    /// the draft is not touched and nothing is redrawn or cleared for it.
    public static func renameChanges(current: String, to name: String) -> Bool {
        current != name
    }
}
