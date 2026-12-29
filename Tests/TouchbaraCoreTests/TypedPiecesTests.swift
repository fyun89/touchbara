import Testing

@testable import TouchbaraCore

/// The cut of a typed text into the pieces one keyboard event carries. The cut is pure: each test
/// reads the pieces back and checks their UTF-16 units and their joined text, so no key event is needed.
@Suite("Typed text pieces")
struct TypedPiecesTests {
    /// The UTF-16 unit count of each piece, in order.
    private func unitCounts(_ pieces: [[UInt16]]) -> [Int] {
        pieces.map(\.count)
    }

    /// The text that the pieces hold, joined in order.
    private func joined(_ pieces: [[UInt16]]) -> String {
        String(decoding: pieces.flatMap { $0 }, as: UTF16.self)
    }

    /// Input: the constant that names the piece size. Expected: 20 units. Why: one keyboard event
    /// carries at most 20 UTF-16 units, and the rule must cut at that size.
    @Test("a piece holds at most 20 UTF-16 units")
    func pieceSizeIsTwentyUnits() {
        #expect(TypedPieces.unitsPerPiece == 20)
    }

    /// Input: exactly 20 plain characters. Expected: one piece of 20 units. Why: the size is inclusive,
    /// so a text of the size is one piece and is not cut.
    @Test("a text of exactly 20 units is one piece")
    func exactlyTwentyUnitsIsOnePiece() {
        let text = String(repeating: "a", count: 20)
        let pieces = TypedPieces.cut(text)
        #expect(unitCounts(pieces) == [20])
        #expect(joined(pieces) == text)
    }

    /// Input: 21 plain characters. Expected: two pieces, of 20 and 1 units. Why: the first unit past
    /// the size starts a new piece, and no unit is lost.
    @Test("21 characters are cut into a piece of 20 and a piece of 1")
    func twentyOneUnitsAreTwoPieces() {
        let text = String(repeating: "a", count: 21)
        let pieces = TypedPieces.cut(text)
        #expect(unitCounts(pieces) == [20, 1])
        #expect(joined(pieces) == text)
    }

    /// Input: 45 plain characters. Expected: pieces of 20, 20 and 5 units, and the pieces joined are the
    /// text. Why: a longer text is typed piece by piece, so every piece fits one keyboard event.
    @Test("45 characters are cut into pieces of 20, 20 and 5 units")
    func longTextIsCutIntoPiecesOfTwenty() {
        let text = String(repeating: "a", count: 45)
        let pieces = TypedPieces.cut(text)
        #expect(unitCounts(pieces) == [20, 20, 5])
        #expect(joined(pieces) == text)
    }

    /// Input: 19 plain characters, then the emoji U+1F642 (two UTF-16 units), then three more
    /// characters. Expected: the emoji does not fit after 19 units, so the first piece holds the 19
    /// characters and the second holds the emoji and the three characters, which is 5 units. Why: an
    /// emoji counts two units, and a cut must not split it in two.
    @Test("an emoji that would pass the limit starts the next piece and is not split")
    func emojiPastTheLimitStartsTheNextPiece() {
        let text = String(repeating: "x", count: 19) + "🙂" + "abc"
        let pieces = TypedPieces.cut(text)
        #expect(unitCounts(pieces) == [19, 5])
        #expect(pieces.allSatisfy { !String(decoding: $0, as: UTF16.self).contains("\u{FFFD}") })
        #expect(joined(pieces) == text)
    }

    /// Input: 18 plain characters, then the emoji (two units), then the letter a. Expected: the emoji
    /// fits exactly, so the first piece is 20 units ending in the emoji, and the letter starts the
    /// second piece. Why: a piece may end on the last unit of an emoji, since the emoji is whole there.
    @Test("an emoji that ends exactly on the limit stays in its piece")
    func emojiEndingOnTheLimitStaysInItsPiece() {
        let text = String(repeating: "x", count: 18) + "🙂" + "a"
        let pieces = TypedPieces.cut(text)
        #expect(unitCounts(pieces) == [20, 1])
        #expect(joined(pieces) == text)
    }

    /// Input: the emoji U+1F642 alone. Expected: one piece of two units. Why: an emoji counts two UTF-16
    /// units, so a single emoji is two units long and is one piece.
    @Test("an emoji counts two units")
    func emojiCountsTwoUnits() {
        let pieces = TypedPieces.cut("🙂")
        #expect(unitCounts(pieces) == [2])
    }

    /// Input: the text "Grüße 你好 🙂" repeated four times. Expected: every piece is at most 20 units,
    /// and the pieces joined are the whole text. Why: a text outside ASCII is cut by its units, and no
    /// character may be dropped or replaced on the way.
    @Test("text outside ASCII is cut into pieces that join back to the text")
    func textOutsideASCIIJoinsBackToTheText() {
        let text = String(repeating: "Grüße 你好 🙂", count: 4)
        let pieces = TypedPieces.cut(text)
        #expect(pieces.allSatisfy { $0.count <= 20 })
        #expect(joined(pieces) == text)
    }

    /// Input: the empty text. Expected: no pieces at all. Why: an empty text has nothing to type, so the
    /// cut yields nothing, and the poster refuses the empty text before it cuts it.
    @Test("an empty text has no pieces")
    func emptyTextHasNoPieces() {
        #expect(TypedPieces.cut("").isEmpty)
    }
}
