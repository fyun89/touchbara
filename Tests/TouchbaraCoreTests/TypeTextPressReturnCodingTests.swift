import Foundation
import Testing

@testable import TouchbaraCore

/// The `pressReturn` flag of the typeText action. The flag is an optional key of the typeText object, as in
/// `{"type":"typeText","text":"Approve","pressReturn":true}`. An absent key reads as false, so a file written
/// before the flag existed reads the same, and a false flag is never written, so such a file keeps its bytes.
@Suite("typeText press Return flag")
struct TypeTextPressReturnCodingTests {
    /// Input: the file form `{"type":"typeText","text":"Approve"}`, which has no `pressReturn` key. Expected: the
    /// action is `.typeText("Approve", pressReturn: false)`. Why: a button written before the flag existed must
    /// not press Return after its text.
    @Test("an absent pressReturn key reads as false")
    func absentFlagReadsAsFalse() throws {
        let action = try decodeJSON(BarAction.self, #"{"type":"typeText","text":"Approve"}"#)
        #expect(action == .typeText("Approve", pressReturn: false))
    }

    /// Input: the file form with `"pressReturn":true`. Expected: the action is
    /// `.typeText("Approve", pressReturn: true)`. Why: the flag that a builder button
    /// writes is read back as it was written.
    @Test("a pressReturn true key reads as true")
    func trueFlagReadsAsTrue() throws {
        let json = #"{"type":"typeText","text":"Approve","pressReturn":true}"#
        #expect(try decodeJSON(BarAction.self, json) == .typeText("Approve", pressReturn: true))
    }

    /// Input: the action `.typeText("Approve", pressReturn: true)`. Expected: the text
    /// `{"pressReturn":true,"text":"Approve","type":"typeText"}`, with sorted keys, and decoding that text gives the
    /// same action back. Why: the flag must survive a save and the next load.
    @Test("a pressReturn true action survives an encode and decode round trip")
    func trueFlagRoundTrips() throws {
        let action = BarAction.typeText("Approve", pressReturn: true)
        let text = try encodeJSON(action)
        #expect(text == #"{"pressReturn":true,"text":"Approve","type":"typeText"}"#)
        #expect(try decodeJSON(BarAction.self, text) == action)
    }

    /// Input: the action `.typeText("Approve", pressReturn: false)`. Expected: the text
    /// `{"text":"Approve","type":"typeText"}`, exactly the bytes of a typeText written before the flag existed.
    /// Why: a false flag is left out of the file, so saving an existing button changes none of its bytes.
    @Test("a pressReturn false is not written, so the old bytes stay the same")
    func falseFlagIsNotWritten() throws {
        let text = try encodeJSON(BarAction.typeText("Approve", pressReturn: false))
        #expect(text == #"{"text":"Approve","type":"typeText"}"#)
    }

    /// Input: a `pressReturn` value that is not a boolean: the text "yes", the text "true" and the number 1.
    /// Expected: each fails to decode. Why: the flag is true or false, and a file that means something else must
    /// not press Return by accident.
    @Test("a pressReturn that is not a boolean is refused", arguments: [#""yes""#, #""true""#, "1"])
    func nonBooleanFlagIsRefused(value: String) {
        let json = #"{"type":"typeText","text":"Approve","pressReturn":\#(value)}"#
        #expect(decodingProblem(BarAction.self, json) != nil, "pressReturn \(value) was read")
    }

    /// Input: a text with a line feed inside it, with `pressReturn` true. Expected: the file fails to decode, as it
    /// does without the flag. Why: a line break inside a phrase stays refused whatever the flag says, so a phrase
    /// can never end a line by itself.
    @Test("a line break stays refused when pressReturn is true")
    func lineBreakStaysRefusedWithTheFlag() {
        let json = #"{"type":"typeText","text":"line\nbreak","pressReturn":true}"#
        #expect(decodingProblem(BarAction.self, json) != nil)
    }
}
