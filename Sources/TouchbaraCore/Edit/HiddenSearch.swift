import Foundation

/// The search of the Hidden list. The query is cut into the words typed, and a row matches
/// when every word appears in its title or in its detail, anywhere in the text, ignoring case and diacritics.
public enum HiddenSearch {
    /// The rows of `rows` that match `query`, in their order. A query of blanks matches every row.
    public static func matching(_ rows: [HiddenRow], query: String) -> [HiddenRow] {
        let words = query.split(whereSeparator: { $0.isWhitespace })
        return rows.filter { row in
            words.allSatisfy { word in
                holdsWord(word, in: row.title) || holdsWord(word, in: row.detail)
            }
        }
    }

    /// True when `text` holds `word`, ignoring case and diacritics.
    private static func holdsWord(_ word: Substring, in text: String) -> Bool {
        text.range(of: word, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
