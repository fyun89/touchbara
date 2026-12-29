/// The id of a group: one or more words of lowercase ASCII letters and digits, joined by single hyphens, such as
/// `function-keys`, `coding` or `coding-2`. A `switchGroup` target has the same syntax.
public struct GroupID: Hashable, Sendable {
    public let rawValue: String

    /// The group the app view draws on: a fixed id that is always a valid group id.
    public static let appView = GroupID(trusted: "touchbara-app-view")

    /// Nil when the text is not an id: it is empty, has an empty word (a leading, trailing or doubled hyphen), or has
    /// a character other than a to z and 0 to 9.
    public init?(_ rawValue: String) {
        let words = rawValue.split(separator: "-", omittingEmptySubsequences: false)
        guard !rawValue.isEmpty, words.allSatisfy(Self.isWord) else { return nil }
        self.rawValue = rawValue
    }

    /// Builds an id for a constant written in this file, which is valid by construction.
    private init(trusted rawValue: String) {
        self.rawValue = rawValue
    }

    /// A word is one or more bytes, each a to z or 0 to 9.
    private static func isWord(_ word: Substring) -> Bool {
        !word.isEmpty && word.utf8.allSatisfy(isLowercaseLetterOrDigit)
    }

    private static func isLowercaseLetterOrDigit(_ byte: UInt8) -> Bool {
        let isLetter = byte >= UInt8(ascii: "a") && byte <= UInt8(ascii: "z")
        let isDigit = byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9")
        return isLetter || isDigit
    }
}
