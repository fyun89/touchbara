import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraSystem

/// The events `TextPoster` builds for a text. Nothing here posts an event and nothing types into any app:
/// every test builds the events and reads them back, so a wrong text, a missing character or a cut in the
/// middle of one is caught before any key reaches the system.
@Suite("text poster")
struct TextPosterTests {
    /// The characters of `event`, read back from the unicode string the event carries, or nil when it carries
    /// no text at all. The buffer holds more than the 20 units one piece can carry.
    private func text(of event: CGEvent) -> String? {
        var units = [UniChar](repeating: 0, count: 64)
        var length: Int = 0
        event.keyboardGetUnicodeString(
            maxStringLength: 64, actualStringLength: &length, unicodeString: &units)
        guard length > 0 else { return nil }
        return String(decoding: Array(units.prefix(Int(length))), as: UTF16.self)
    }

    /// The text of every event of `events`, in order. Every event of a poster carries the piece it types, so
    /// an event with no text is a failure of the test.
    private func texts(of events: [CGEvent]) throws -> [String] {
        try events.enumerated().map { index, event in
            try #require(text(of: event), "event \(index) carries no text")
        }
    }

    /// The pieces of `typed`: the text of each key down event, which is the text its key up repeats.
    private func pieces(_ typed: [String]) -> [String] {
        stride(from: 0, to: typed.count, by: 2).map { typed[$0] }
    }

    /// The texts that cannot be typed, each with the name a failure shows.
    private static let refused: [(name: String, text: String)] = [
        ("an empty text", ""),
        ("201 characters", String(repeating: "x", count: 201)),
        ("a line feed", "line\nbreak"),
        ("a carriage return", "line\rbreak"),
        ("a tab", "tab\there"),
        ("a line separator", "line\u{2028}break"),
        ("a paragraph separator", "line\u{2029}break"),
        ("a bell", "bell\u{0007}break")
    ]

    /// The characters macOS keeps for its own function keys, in the block U+F700 to U+F8FF, with the name
    /// a failure shows. U+F728 is the forward delete key, so an event carrying it deletes characters
    /// instead of typing them.
    private static let functionKeys: [(name: String, text: String)] = [
        ("a text holding U+F700", "fn\u{F700}key"),
        ("a text holding U+F728, the forward delete key", "fn\u{F728}key"),
        ("a text holding U+F746", "fn\u{F746}key")
    ]

    /// Checks that `TextPoster.events(for: text)` refuses `text`: it throws `SystemError.failed` and builds
    /// no event at all. A text that is accepted, or an error of another kind, records an issue naming the
    /// text.
    private func expectRefusal(_ text: String, named name: String) {
        do {
            let events = try TextPoster.events(for: text)
            Issue.record("\(name) was accepted and built \(events.count) events, so it must be refused")
        } catch let error as SystemError {
            guard case .failed = error else {
                Issue.record("\(name) threw \(error), which is not SystemError.failed")
                return
            }
        } catch {
            Issue.record("\(name) threw \(error), which is not a SystemError")
        }
    }

    /// Input: the text "Approve". Expected: exactly two events, a key down and a key up, each with virtual
    /// key 0, empty flags and the whole text as its unicode string. Why: a short text is one piece, and a
    /// piece is typed as one key down followed by one key up.
    @Test("a short text gives one key down and one key up that both carry the text")
    func shortTextGivesTwoEvents() throws {
        let events = try TextPoster.events(for: "Approve")
        #expect(events.count == 2)
        #expect(events.map(\.type) == [.keyDown, .keyUp])
        for event in events {
            #expect(event.getIntegerValueField(.keyboardEventKeycode) == 0)
            #expect(event.flags == CGEventFlags())
        }
        #expect(try texts(of: events) == ["Approve", "Approve"])
    }

    /// Input: the text "Grüße 你好", which is outside ASCII. Expected: both events carry every one of its eight
    /// characters. Why: a text outside ASCII is typed as it was written, and no character may be dropped or
    /// replaced while the text is cut into UTF-16 pieces.
    @Test("a text outside ASCII keeps every character")
    func textOutsideASCIIKeepsEveryCharacter() throws {
        let events = try TextPoster.events(for: "Grüße 你好")
        let typed = try texts(of: events)
        #expect(typed.count == 2)
        #expect(typed.allSatisfy { $0 == "Grüße 你好" })
    }

    /// Input: 45 plain characters. Expected: three pieces of 20, 20 and 5 UTF-16 units, so six events in
    /// three down and up pairs, and the pieces joined are the text again. Why: one keyboard event holds at
    /// most 20 UTF-16 units, so a longer text is typed piece by piece and no unit is lost.
    @Test("45 characters are typed in pieces of 20, 20 and 5, two events per piece")
    func longTextIsCutIntoPieces() throws {
        let text = String(repeating: "a", count: 45)
        let events = try TextPoster.events(for: text)
        #expect(events.count == 6)
        #expect(events.map(\.type) == [.keyDown, .keyUp, .keyDown, .keyUp, .keyDown, .keyUp])
        let typed = try texts(of: events)
        #expect(typed[0] == typed[1])
        #expect(typed[2] == typed[3])
        #expect(typed[4] == typed[5])
        let typedPieces = pieces(typed)
        #expect(typedPieces.map(\.utf16.count) == [20, 20, 5])
        #expect(typedPieces.joined() == text)
    }

    /// Input: 19 plain characters, then the emoji, then three more. Expected: four events, the first piece
    /// holding the 19 plain characters and the second holding the emoji and the three characters, every piece
    /// being text on its own, and the pieces joined being the whole text. Why: a piece holds at most 20
    /// UTF-16 units, and the emoji takes two of them, so a cut after 20 units would split the emoji and type
    /// half a character.
    @Test("an emoji on a piece boundary is not cut in two")
    func emojiOnABoundaryIsNotCutInTwo() throws {
        let text = String(repeating: "x", count: 19) + "🙂" + "abc"
        let events = try TextPoster.events(for: text)
        #expect(events.count == 4)
        let typedPieces = pieces(try texts(of: events))
        #expect(typedPieces == [String(repeating: "x", count: 19), "🙂abc"])
        #expect(typedPieces.allSatisfy { $0.utf16.count <= 20 })
        #expect(typedPieces.allSatisfy { !$0.contains("\u{FFFD}") }, "a piece holds half an emoji")
        #expect(typedPieces.joined() == text)
    }

    /// Input: a text of exactly 200 characters, which is the limit. Expected: it is accepted and typed in ten
    /// pieces, so 20 events, and the pieces joined are the whole text. Why: the limit is inclusive, so a text
    /// of the limit types all of it.
    @Test("a text of exactly the limit is accepted and typed in ten pieces")
    func textOfTheLimitIsAccepted() throws {
        let text = String(repeating: "a", count: 200)
        let events = try TextPoster.events(for: text)
        #expect(events.count == 20)
        #expect(pieces(try texts(of: events)).joined() == text)
    }

    /// Input: each text of `refused`, including an empty text and a text of 201 characters. Expected:
    /// `TextPoster.events(for:)` throws `SystemError.failed` for each and builds nothing. Why: a text that
    /// cannot be typed must type nothing at all, so the check runs before any event is made.
    @Test("a text that cannot be typed is refused with SystemError.failed")
    func refusesTextsThatCannotBeTyped() {
        for entry in Self.refused {
            expectRefusal(entry.text, named: entry.name)
        }
    }

    /// Input: the texts "fn" plus U+F700 plus "key", the same for U+F728 and for U+F746. Expected:
    /// `TextPoster.events(for:)` throws `SystemError.failed` for each and builds no event at all. Why: macOS
    /// keeps U+F700 to U+F8FF for its own function keys, so such a character presses a key of its own instead
    /// of arriving as typed text, and U+F728 is the forward delete key: a text of 200 of them would delete up
    /// to 200 characters in the app in front. Today the poster accepts each text and builds its events, so
    /// these checks fail until the rule refuses the block. No event is posted and nothing is typed.
    @Test("a function-key character is refused with SystemError.failed")
    func refusesFunctionKeyCharacters() {
        for entry in Self.functionKeys {
            expectRefusal(entry.text, named: entry.name)
        }
    }
}
