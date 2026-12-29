/// What committing the text of the group name field does: the name the draft stores, or the note the
/// field shows while it stays open. Pure, so the field and the tests read one rule.
public enum GroupRenameAnswer: Equatable, Sendable {
    /// The name is accepted. `name` is the text as `GroupNaming.cleaned` keeps it, which the draft stores.
    case commit(name: String)
    /// The name is refused. The field stays open and shows `note`.
    case refuse(note: String)
}

/// The rules of the group name field: how far the field takes typing, and what committing a text answers.
/// The name rules and both sentences belong to `GroupNaming` and `GroupLimits`, so nothing here restates
/// them.
public enum GroupRename {
    /// The most characters the name field takes: the upper limit of `GroupLimits.nameLengthRange`.
    public static let maxFieldLength = GroupLimits.nameLengthRange.upperBound

    /// True when the field may hold `text`, that is when it has no more than `maxFieldLength` characters.
    public static func fits(_ text: String) -> Bool {
        text.count <= maxFieldLength
    }

    /// `text` cut to `maxFieldLength` characters, which is what the field keeps when a change would pass
    /// the limit. A text within the limit comes back as it is.
    public static func clipped(_ text: String) -> String {
        fits(text) ? text : String(text.prefix(maxFieldLength))
    }

    /// The answer to committing `text` as the name of the group `id` among `groups`. The group keeps its
    /// own name, so a rename to the name it has is no clash. Without a problem from `GroupNaming`, the
    /// answer is the cleaned name; with one, it is the note of that problem.
    public static func answer(
        for text: String, in groups: [BarGroup], renaming id: GroupID
    ) -> GroupRenameAnswer {
        guard let problem = GroupNaming.problem(with: text, in: groups, renaming: id) else {
            return .commit(name: GroupNaming.cleaned(text))
        }
        return .refuse(note: note(for: problem))
    }

    /// The sentence a refused name shows: the name sentence for an empty or a taken name, and the length
    /// sentence for a name that is too long.
    public static func note(for problem: GroupNameProblem) -> String {
        switch problem {
        case .empty, .duplicate:
            return GroupNaming.invalidNameNote
        case .tooLong:
            return GroupNaming.tooLongNote
        }
    }
}
