/// The ids of builder buttons. A button's id is made once from its title: "button-" and the
/// title's words in lower case with accents removed, joined by hyphens. Two buttons never share an id, so a
/// taken id gets the first free "-2", "-3" and so on, checked against every group and Hidden.
public enum ButtonIdentity {
    /// The id a button with `title` starts from. A title with no letter from a to z has no word to name it,
    /// so its id is "button" alone.
    public static func baseID(forTitle title: String) -> String {
        let folded = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .lowercased()
        let words = folded.split(whereSeparator: { !isWordCharacter($0) }).map(String.init)
        guard words.contains(where: { $0.contains(where: \.isLetter) }) else { return "button" }
        return (["button"] + words).joined(separator: "-")
    }

    /// The first id that no button holds: `base` itself, then `base-2`, `base-3` and so on.
    public static func freeID(base: String, taken: Set<String>) -> String {
        guard taken.contains(base) else { return base }
        var number = 2
        while taken.contains("\(base)-\(number)") {
            number += 1
        }
        return "\(base)-\(number)"
    }

    /// A letter or digit from the ASCII set, which is all an id is made of.
    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character.isNumber)
    }
}
