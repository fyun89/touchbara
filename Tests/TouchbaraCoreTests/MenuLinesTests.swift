import Testing

@testable import TouchbaraCore

/// The wrapping of a long status-menu line: words stay whole, lines stay within the limit, and the last
/// line says when text was left out.
@Suite("Wrapping a status menu line")
struct MenuLinesTests {
    /// Twelve words of five characters each, "word1" to "word12".
    static let words = (1...12).map { "word\($0)" }
    /// The twelve words as one line of text.
    static let twelveWords = words.joined(separator: " ")

    /// Input: the empty text "". Expected: no lines, no truncation and an empty `text`. Why: a menu item
    /// with nothing to say shows nothing, and an empty line would leave a gap in the menu.
    @Test("empty text gives no lines and no truncation")
    func emptyTextGivesNoLines() {
        let wrapped = MenuLines.wrap("")
        #expect(wrapped.lines == [])
        #expect(wrapped.isTruncated == false)
        #expect(wrapped.text == "")
    }

    /// Input: a text of spaces and a newline only. Expected: no lines. Why: blank text holds no word.
    @Test("text of only whitespace gives no lines")
    func whitespaceOnlyTextGivesNoLines() {
        #expect(MenuLines.wrap("   \n  ").lines == [])
    }

    /// Input: "Hello there", with two spaces between the words. Expected: one line, "Hello there", and no
    /// truncation. Why: text that fits is shown as it is, with the words joined by single spaces.
    @Test("text that fits on one line is shown unchanged")
    func shortTextIsUnchanged() {
        let wrapped = MenuLines.wrap("Hello  there")
        #expect(wrapped.lines == ["Hello there"])
        #expect(wrapped.isTruncated == false)
    }

    /// Input: the twelve words, which need two lines of 60 characters or less. Expected: ten words on the
    /// first line (59 characters) and the last two on the second. Why: the menu fills a line greedily and
    /// never cuts a word.
    @Test("twelve five-character words wrap to two whole-word lines within 60 characters")
    func wordsWrapAtWordBoundaries() {
        let wrapped = MenuLines.wrap(Self.twelveWords)
        #expect(wrapped.lines.count == 2)
        #expect(wrapped.lines.allSatisfy { $0.count <= 60 })
        #expect(wrapped.lines.first == Self.words.prefix(10).joined(separator: " "))
        #expect(wrapped.lines.last == "word11 word12")
    }

    /// Input: eight words at a limit of 11 characters, which fill exactly four lines of 11 characters.
    /// Expected: four lines, every one of them 11 characters long, and no truncation. Why: text that fills
    /// the allowed lines exactly is not cut, so the user reads all of it.
    @Test("text that needs exactly the allowed number of lines is not truncated")
    func exactlyFourLinesIsNotTruncated() {
        let text = Self.words.prefix(8).joined(separator: " ")
        let wrapped = MenuLines.wrap(text, limit: 11, maxLines: 4)
        #expect(wrapped.lines == ["word1 word2", "word3 word4", "word5 word6", "word7 word8"])
        #expect(wrapped.isTruncated == false)
    }

    /// Input: the ten words at a limit of 11 characters and one line only. Expected: "word1 word" followed
    /// by the ellipsis, 11 characters in all. Why: a line that already fills the width gives one of its
    /// characters to the ellipsis, so no line of the menu is ever wider than the limit.
    @Test("a last line that fills the width gives one character to the ellipsis")
    func fullLastLineGivesUpOneCharacter() {
        let text = Self.words.prefix(10).joined(separator: " ")
        let wrapped = MenuLines.wrap(text, limit: 11, maxLines: 1)
        #expect(wrapped.lines == ["word1 word\u{2026}"])
        #expect(wrapped.lines.last?.count == 11)
        #expect(wrapped.isTruncated == true)
    }

    /// Input: ten words at a limit of 11 characters, which need five lines. Expected: four lines, the last
    /// one ending in the ellipsis, and `isTruncated` true. Why: the menu shows at most four lines and has
    /// to say that text was left out.
    @Test("five lines are cut to four with an ellipsis on the last line")
    func moreLinesThanAllowedAreCut() {
        let text = Self.words.prefix(10).joined(separator: " ")
        let wrapped = MenuLines.wrap(text, limit: 11, maxLines: 4)
        #expect(wrapped.lines.count == 4)
        #expect(wrapped.isTruncated == true)
        #expect(wrapped.lines.last == "word7 word\u{2026}")
        #expect(wrapped.lines.allSatisfy { $0.count <= 11 })
    }

    /// Input: thirteen words at a limit of 18 characters and two lines. Expected: two lines, the second one
    /// the three words it holds plus the ellipsis, and 18 characters or fewer on every line. Why: a line
    /// that is shorter than the limit keeps all of its words and only gives the ellipsis room at the end.
    @Test("a shorter last line keeps its words and adds the ellipsis")
    func shorterLastLineKeepsItsWords() {
        let text = Self.words.prefix(13).joined(separator: " ")
        let wrapped = MenuLines.wrap(text, limit: 18, maxLines: 2)
        #expect(wrapped.lines == ["word1 word2 word3", "word4 word5 word6\u{2026}"])
        #expect(wrapped.isTruncated == true)
    }

    /// Input: one word of 130 characters at the default limit. Expected: two lines of 60 characters and a
    /// last line of 10 characters, no line longer than 60 and no truncation. Why: a word with no space in
    /// it cannot be moved to the next line, so it is cut and the rest goes on the lines after it.
    @Test("a word of 130 characters is cut into pieces of 60 characters")
    func singleLongWordIsCutIntoPieces() {
        let word = String(repeating: "x", count: 130)
        let wrapped = MenuLines.wrap(word)
        #expect(wrapped.lines.count == 3)
        #expect(wrapped.lines[0].count == 60)
        #expect(wrapped.lines[1].count == 60)
        #expect(wrapped.lines[2] == String(repeating: "x", count: 10))
        #expect(wrapped.isTruncated == false)
    }

    /// Input: one word of exactly 60 characters. Expected: that word as one line, whole. Why: a word that
    /// reaches the limit exactly is not longer than it, so nothing is cut.
    @Test("a word of exactly the limit is one whole line")
    func wordOfExactlyTheLimitIsWhole() {
        let word = String(repeating: "y", count: 60)
        #expect(MenuLines.wrap(word).lines == [word])
    }

    /// Input: the real set-aside failure sentence with a 90-character reason. Expected: at most four
    /// lines, none over 60 characters, and no truncation. Why: the menu shows this text today.
    @Test("the real set-aside failure sentence fits in four lines of 60 characters")
    func setAsideFailureSentenceFits() {
        let reason = String(repeating: "r", count: 90)
        let text =
            "Config: Could not set the old config file aside: \(reason). This run uses the defaults"
            + " and the file was not changed."
        let wrapped = MenuLines.wrap(text)
        #expect(wrapped.lines.count <= 4)
        #expect(wrapped.lines.allSatisfy { $0.count <= 60 })
        #expect(wrapped.isTruncated == false)
    }

    /// Input: "one two three four" at a limit of 5 and two lines. Expected: "one", then "two\u{2026}". Why:
    /// the limit and the number of lines are parameters, so one rule serves a narrow menu and a wide one.
    @Test("a custom limit and a custom line count are used as given")
    func customLimitAndMaxLines() {
        let wrapped = MenuLines.wrap("one two three four", limit: 5, maxLines: 2)
        #expect(wrapped.lines == ["one", "two\u{2026}"])
        #expect(wrapped.isTruncated == true)
    }

    /// Input: the wrapped twelve words. Expected: their lines joined with a newline. Why: a menu item shows
    /// its lines as one text, and a newline is the only way one item can hold four of them.
    @Test("the lines are joined with a newline in text")
    func textJoinsLinesWithNewline() {
        let wrapped = MenuLines.wrap(Self.twelveWords)
        #expect(wrapped.text == wrapped.lines.joined(separator: "\n"))
    }
}
