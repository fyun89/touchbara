import Foundation

/// A wrapped status-menu line: the lines it holds, and whether the text did not fit. The menu takes its
/// words from here, so the width of the menu never depends on measuring text in AppKit.
public struct MenuLines: Equatable, Sendable {
    /// The longest line, in characters.
    public static let defaultLimit = 60
    /// The most lines an item shows.
    public static let defaultMaxLines = 4
    /// The wrapped lines, in order. Empty when the text holds no word at all.
    public let lines: [String]
    /// True when the text did not fit in `maxLines` and the last line ends in an ellipsis.
    public let isTruncated: Bool

    /// The lines joined with "\n", which is what one menu item shows.
    public var text: String {
        lines.joined(separator: "\n")
    }

    init(lines: [String], isTruncated: Bool) {
        self.lines = lines
        self.isTruncated = isTruncated
    }

    /// Wraps `text` for a menu line of at most `limit` characters and at most `maxLines` lines. Words stay
    /// whole, one word only is cut, and text that needs more lines than `maxLines` is cut with an ellipsis.
    ///
    /// - Parameters:
    ///   - text: the words to wrap. Any whitespace separates them and empty pieces are dropped.
    ///   - limit: the longest line in characters. A value below 2 is a programmer error.
    ///   - maxLines: the most lines to keep. A value below 1 is a programmer error.
    public static func wrap(
        _ text: String, limit: Int = defaultLimit, maxLines: Int = defaultMaxLines
    ) -> MenuLines {
        precondition(limit >= 2, "MenuLines.wrap needs a limit of 2 characters or more, got \(limit)")
        precondition(maxLines >= 1, "MenuLines.wrap needs at least one line, got \(maxLines)")
        let words = Self.words(in: text)
        guard !words.isEmpty else {
            return MenuLines(lines: [], isTruncated: false)
        }
        return Self.cut(Self.fill(words, limit: limit), limit: limit, maxLines: maxLines)
    }

    /// The words of `text`: split on any whitespace, with the empty pieces dropped.
    private static func words(in text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map { String($0) }
    }

    /// Fills the lines greedily: a word joins the current line while that line stays within `limit`, and
    /// otherwise starts a new line. A word of more than `limit` characters on its own is cut into pieces of
    /// `limit`.
    private static func fill(_ words: [String], limit: Int) -> [String] {
        var lines: [String] = []
        var current = ""
        for word in words {
            if word.count > limit {
                Self.longWord(word, limit: limit, current: &current, into: &lines)
            } else if current.isEmpty {
                current = word
            } else if current.count + 1 + word.count > limit {
                lines.append(current)
                current = word
            } else {
                current += " " + word
            }
        }
        if !current.isEmpty {
            lines.append(current)
        }
        return lines
    }

    /// Cuts one word of more than `limit` characters: its full pieces become lines of their own, and the
    /// piece that is left over becomes the current line, so no line grows past `limit`. A word that is a
    /// whole number of pieces leaves nothing over, and then every piece is a line.
    private static func longWord(
        _ word: String, limit: Int, current: inout String, into lines: inout [String]
    ) {
        if !current.isEmpty {
            lines.append(current)
            current = ""
        }
        let pieces = Self.pieces(of: word, size: limit)
        guard word.count % limit != 0 else {
            lines.append(contentsOf: pieces)
            return
        }
        lines.append(contentsOf: pieces.dropLast())
        current = pieces[pieces.count - 1]
    }

    /// `word` cut into chunks of at most `size` characters, the last one shorter when `size` does not
    /// divide it.
    private static func pieces(of word: String, size: Int) -> [String] {
        var rest = Substring(word)
        var pieces: [String] = []
        while !rest.isEmpty {
            let end = rest.index(rest.startIndex, offsetBy: size, limitedBy: rest.endIndex) ?? rest.endIndex
            pieces.append(String(rest[..<end]))
            rest = rest[end...]
        }
        return pieces
    }

    /// Keeps the first `maxLines` lines. When there are more, the last kept line ends in an ellipsis and
    /// `isTruncated` is true, so the menu says that text was left out.
    private static func cut(_ lines: [String], limit: Int, maxLines: Int) -> MenuLines {
        guard lines.count > maxLines else {
            return MenuLines(lines: lines, isTruncated: false)
        }
        var kept = Array(lines.prefix(maxLines))
        let last = kept[maxLines - 1]
        // A line that fills the width gives one character to the ellipsis, so no line passes the limit.
        let marked = last.count == limit ? String(last.prefix(limit - 1)) + "\u{2026}" : last + "\u{2026}"
        kept[maxLines - 1] = marked
        return MenuLines(lines: kept, isTruncated: true)
    }
}
