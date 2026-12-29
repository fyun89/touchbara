import Foundation

/// The problems a group name can have, in the order `GroupNaming.problem` checks them: no text
/// at all, more text than a name may hold, and text another group already uses.
public enum GroupNameProblem: Equatable, Sendable {
    /// The text holds no name at all, once the control characters are dropped and the edges are
    /// trimmed. A group always shows a name, so a name with nothing in it is refused.
    case empty
    /// The name is longer than `GroupLimits.nameLengthRange` allows. The count is in characters,
    /// so one emoji is one character and the UTF-16 units never make a name too long.
    case tooLong
    /// Another group already uses the name in another spelling of its case, the pair
    /// `ConfigDocument` refuses when it reads a file. A group keeps its own name.
    case duplicate
}

/// The rules a group name follows: the text a name keeps, the problem a refused name has, the
/// name a new group starts with, and the id a name gets. Pure, so one text gives one answer.
public enum GroupNaming {
    /// The name a new group starts with, and the name `freshName` avoids.
    public static let newGroupName = "New Group"
    /// The sentence the name field shows under a name another group already uses.
    public static let invalidNameNote = "Choose a name that no other group uses."
    /// The sentence the name field shows under a name that is too long.
    public static let tooLongNote = "Use \(GroupLimits.nameLengthRange.upperBound) characters or fewer."

    /// The id a name with no letter a to z gets: an id holds a to z and 0 to 9 only (`GroupID`), so such a
    /// name leaves no word an id could be built from.
    private static let fallbackID = "group"

    /// The text a name keeps from what the user typed: every control character, and every
    /// line and paragraph separator, dropped wherever it sits, and the spaces and line breaks
    /// at both edges trimmed. A name is one line, so a pasted line break or a pasted soft break goes rather
    /// than breaking the field, while the spaces inside stay.
    public static func cleaned(_ raw: String) -> String {
        let kept = raw.unicodeScalars.filter { !isDropped($0) }.map { String($0) }.joined()
        return ConfigDocument.trimmedName(kept)
    }

    /// The first problem `raw` has as a group name, or nil when a group can take it. The checks
    /// run empty, then too long, then duplicate, so a name that is both too long and taken
    /// reports too long. `renaming` is the id of the group being renamed, the one group that may
    /// keep its own name.
    public static func problem(
        with raw: String, in groups: [BarGroup], renaming: GroupID?
    ) -> GroupNameProblem? {
        let name = cleaned(raw)
        guard !name.isEmpty else { return .empty }
        guard GroupLimits.nameLengthRange.contains(name.count) else { return .tooLong }
        return isTaken(name, in: groups, renaming: renaming) ? .duplicate : nil
    }

    /// The name a new group takes from `base`, the text it starts from: `base` itself when no group uses
    /// that name, else the first of "<base> 2", "<base> 3" and so on that no group uses. Names are read
    /// through `sameName`, so edge spaces and case do not free a name another group already uses. Two
    /// groups never carry one name, and a number left free is filled.
    ///
    /// `base` is the name a copy of an app starts from, such as "Chrome", so the copies of one app take
    /// "Chrome", "Chrome 2", "Chrome 3", while an ordinary new group takes its own series. It defaults
    /// to "New Group", `GroupNaming.newGroupName`, so the call made before a base was offered keeps
    /// giving "New Group", "New Group 2" and so on.
    public static func freshName(in groups: [BarGroup], base: String = GroupNaming.newGroupName) -> String {
        let taken = Set(groups.map { sameName($0.name) })
        var number = 1
        while taken.contains(sameName(freshName(base: base, number: number))) {
            number += 1
        }
        return freshName(base: base, number: number)
    }

    /// The id a name gets: its words, folded to a to z and 0 to 9 and joined by single hyphens,
    /// with the first free number when an id is taken. `GroupID.appView` always counts as taken,
    /// even when the caller lists none, so a made name never takes it (`GroupID`).
    public static func id(for name: String, reserved: Set<GroupID>) -> GroupID {
        firstFree(base: base(of: name), taken: reserved.union([GroupID.appView]))
    }

    /// The name of the group with `number` in the series `base` takes: `base` itself for 1,
    /// "<base> 2" for 2, "<base> 3" for 3 and so on.
    private static func freshName(base: String, number: Int) -> String {
        number == 1 ? base : "\(base) \(number)"
    }

    /// True when a group other than the one being renamed already uses `name`. Only the group being
    /// renamed is kept out of the check, so a rename to its own name is allowed and to another is not.
    private static func isTaken(_ name: String, in groups: [BarGroup], renaming: GroupID?) -> Bool {
        let wanted = sameName(name)
        return groups.contains { isOther($0, renaming: renaming) && sameName($0.name) == wanted }
    }

    /// True when `group` is not the group being renamed, so its name is one a new name has to avoid.
    private static func isOther(_ group: BarGroup, renaming: GroupID?) -> Bool {
        guard let renamed = renaming else { return true }
        return group.id != renamed
    }

    /// A name as it is compared with another name: trimmed of spaces and line breaks, and without
    /// case. This delegates to `ConfigDocument.nameKey`, the one home of that reading, which
    /// `ConfigDocument` uses when it refuses two groups with one name, so the field and the
    /// reader agree on which name is taken.
    private static func sameName(_ name: String) -> String {
        ConfigDocument.nameKey(name)
    }

    /// The id a fresh name starts from: the words of `name` joined by single hyphens, or
    /// `fallbackID` when the name holds no letter a to z at all, since it leaves no word for one.
    private static func base(of name: String) -> String {
        let folded = name.folding(options: .diacriticInsensitive, locale: nil).lowercased()
        guard folded.contains(where: isLatinLetter) else { return fallbackID }
        return words(of: folded).joined(separator: "-")
    }

    /// The words of `folded`, the name folded and lowercased: each run of a to z or 0 to 9 in
    /// order, with every other character, a space or a hyphen included, a break between the runs.
    private static func words(of folded: String) -> [String] {
        folded.split(whereSeparator: { !isWordCharacter($0) }).map { String($0) }
    }

    /// The first id no taken id uses: `base` while it is free, else `base-2`, `base-3` and so on,
    /// so the ids in a config stay unique.
    private static func firstFree(base: String, taken: Set<GroupID>) -> GroupID {
        let plain = parsed(base)
        guard taken.contains(plain) else { return plain }
        return numbered(base: base, taken: taken, number: 2)
    }

    /// The numbered id `base-number`, the first of `base-2`, `base-3` and so on no taken id uses.
    private static func numbered(base: String, taken: Set<GroupID>, number: Int) -> GroupID {
        let candidate = parsed("\(base)-\(number)")
        guard !taken.contains(candidate) else {
            return numbered(base: base, taken: taken, number: number + 1)
        }
        return candidate
    }

    /// The id of `text`, failing loudly when the text is not an id. Every candidate here is built
    /// from a to z, 0 to 9 and single hyphens, so a nil answer means the rule broke, and a wrong
    /// id is worse than a crash.
    private static func parsed(_ text: String) -> GroupID {
        guard let id = GroupID(text) else {
            preconditionFailure("GroupNaming built an invalid id: \(text)")
        }
        return id
    }

    /// True when `scalar` is dropped from a name: a control character, a line break, a tab or NUL,
    /// or a line or paragraph separator, none of which a name keeps.
    private static func isDropped(_ scalar: Unicode.Scalar) -> Bool {
        let category = scalar.properties.generalCategory
        return category == .control || category == .lineSeparator || category == .paragraphSeparator
    }

    /// True when `character` is a letter a to z. `folded` is folded and lowercased, so an ASCII
    /// letter here is never A to Z, which is what makes a name with no letter a to z easy to spot.
    private static func isLatinLetter(_ character: Character) -> Bool {
        character.isASCII && character.isLetter
    }

    /// True when `character` is a to z or 0 to 9, the only characters an id holds (`GroupID`).
    /// `folded` is folded and lowercased, so a letter here is always a to z.
    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character.isNumber)
    }
}
