import Foundation
import Testing

@testable import TouchbaraCore

/// The `typeText` button action, whose file form is `{"type":"typeText","text":"Approve"}`. Only a text that
/// can really be typed is accepted: it is not empty, it holds at most `BarAction.typeTextLimit` characters,
/// and it carries no control character, because such a character presses a key of its own instead of arriving
/// as text. The config file reader must know the keys of this action too, or it warns about them and the next
/// save drops them.
@Suite("typeText action")
struct TypeTextCodingTests {
    /// The actions of the round trip test: a plain text, and a text outside ASCII that comes back as it is.
    static let samples: [BarAction] = [
        .typeText("Approve"),
        .typeText("Grüße 你好 🙂")
    ]

    /// The text of exactly `BarAction.typeTextLimit` characters, the longest text that may still be typed.
    private static let atTheLimit = String(repeating: "x", count: BarAction.typeTextLimit)

    /// The file form of a typeText action. `jsonText` is the JSON text of the action's `text`, escapes
    /// included, because a JSON file cannot hold a line break inside a string.
    private static func fileForm(_ jsonText: String) -> String {
        #"{"type":"typeText","text":"\#(jsonText)"}"#
    }

    /// Each text that cannot be typed: the name a failure shows, the text as it would be typed, and the file
    /// form that holds it. One list serves the decoder and the rule, so both are checked on the same texts.
    private static func refusedTexts() -> [(name: String, text: String, json: String)] {
        let tooLong = String(repeating: "x", count: BarAction.typeTextLimit + 1)
        return [
            ("empty text", "", fileForm("")),
            ("201 characters", tooLong, fileForm(tooLong)),
            ("a line feed", "line\nbreak", fileForm(#"line\nbreak"#)),
            ("a carriage return", "line\rbreak", fileForm(#"line\rbreak"#)),
            ("a tab", "tab\there", fileForm(#"tab\there"#)),
            ("a line separator", "line\u{2028}break", fileForm(#"line\u2028break"#)),
            ("a paragraph separator", "line\u{2029}break", fileForm(#"line\u2029break"#)),
            ("a bell", "bell\u{0007}break", fileForm(#"bell\u0007break"#))
        ]
    }

    /// Each character macOS keeps for its own function keys, in the block U+F700 to U+F8FF, with the name a
    /// failure shows, the text as it would be typed, and the file form that holds the character as its JSON
    /// escape. U+F728 is the forward delete key.
    private static func functionKeyTexts() -> [(name: String, text: String, json: String)] {
        return [
            ("U+F700", "fn\u{F700}key", fileForm(#"fn\uF700key"#)),
            ("U+F728, the forward delete key", "fn\u{F728}key", fileForm(#"fn\uF728key"#)),
            ("U+F746", "fn\u{F746}key", fileForm(#"fn\uF746key"#))
        ]
    }

    /// A text of exactly `BarAction.typeTextLimit` copies of U+F728. It sits at the limit, so only the
    /// function-key rule can refuse it, and 200 of them would delete 200 characters in the app in front.
    private static let functionKeyRun = String(repeating: "\u{F728}", count: BarAction.typeTextLimit)

    /// The file form of `functionKeyRun`: each copy is the escape `\uF728`, so the file holds 200 of them.
    private static let functionKeyRunFileForm = fileForm(
        String(repeating: #"\uF728"#, count: BarAction.typeTextLimit)
    )

    /// One version 2 file whose single group holds the items of JSON text `items`.
    private static func configFile(items: String) -> String {
        #"{"version":2,"unused":[],"groups":[{"id":"coding","name":"Coding","items":[\#(items)]}]}"#
    }

    /// The action of the first item of the first group in the written bytes `data`, read without the reader,
    /// so a test checks the bytes themselves.
    private func writtenAction(of data: Data) throws -> [String: Any] {
        let file = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let groups = try #require(file["groups"] as? [[String: Any]])
        let group = try #require(groups.first)
        let items = try #require(group["items"] as? [[String: Any]])
        let item = try #require(items.first)
        return try #require(item["action"] as? [String: Any])
    }

    /// Input: a typeText action, one plain and one outside ASCII. Expected: encoding it and decoding the text
    /// back gives the same action. Why: a saved file must type the same text on the next launch.
    @Test("a typeText survives an encode and decode round trip", arguments: TypeTextCodingTests.samples)
    func roundTrips(action: BarAction) throws {
        let text = try encodeJSON(action)
        #expect(try decodeJSON(BarAction.self, text) == action)
    }

    /// Input: the action `.typeText("Approve")`. Expected: exactly the text
    /// `{"text":"Approve","type":"typeText"}`. Why: every written key is sorted, so this action
    /// reads like the other actions of a file.
    @Test("a typeText is written with sorted keys, exactly as the file holds it")
    func writesReadableJSON() throws {
        #expect(try encodeJSON(BarAction.typeText("Approve")) == #"{"text":"Approve","type":"typeText"}"#)
    }

    /// Input: the file form `{"type":"typeText","text":"Approve"}`. Expected: the action
    /// `.typeText("Approve")`. Why: this is the form a hand written file uses, and it is the only
    /// form the app reads.
    @Test("a typeText in the file form decodes to its text")
    func decodesTheFileForm() throws {
        let action = try decodeJSON(BarAction.self, #"{"type":"typeText","text":"Approve"}"#)
        #expect(action == .typeText("Approve"))
    }

    /// Input: each refused text of `refusedTexts()`, in its file form. Expected: each fails to decode, so no
    /// text that cannot be typed reaches the bar. Why: a control character would press a key of its own, and
    /// a text of more than the limit cannot be typed in one action. The wording of the refusal is not pinned
    /// here, only that the reader refuses it.
    @Test("a typeText whose text cannot be typed is refused when it is decoded")
    func refusesTextsThatCannotBeTyped() {
        for entry in Self.refusedTexts() {
            #expect(decodingProblem(BarAction.self, entry.json) != nil, "\(entry.name)")
        }
    }

    /// Input: `{"type":"typeText"}`, which holds no text key. Expected: it is refused, and the message does
    /// not call the action unknown. Why: `typeText` is an action this version knows, so what is missing is
    /// the text, not the type. The unknown case is `teleport` in BarActionCodingTests. The wording is not
    /// pinned, only the refusal and that the type is not called unknown.
    @Test("a typeText with no text key is refused, and the action is not called unknown")
    func refusesAMissingTextKey() {
        let problem = decodingProblem(BarAction.self, #"{"type":"typeText"}"#)
        #expect(problem != nil)
        #expect(
            problem?.contains("unknown action type") == false,
            "the message called the action unknown: \(problem ?? "")"
        )
    }

    /// Input: a text of exactly `typeTextLimit` characters, and the text `Grüße 你好 🙂`. Expected: both decode.
    /// Why: the limit is inclusive, and a text outside ASCII is typed exactly as it was written.
    @Test("a text of exactly the limit and a text outside ASCII are accepted")
    func acceptsTheLimitAndTextOutsideASCII() throws {
        let atLimit = try decodeJSON(BarAction.self, Self.fileForm(Self.atTheLimit))
        #expect(atLimit == .typeText(Self.atTheLimit))
        let unicode = try decodeJSON(BarAction.self, #"{"type":"typeText","text":"Grüße 你好 🙂"}"#)
        #expect(unicode == .typeText("Grüße 你好 🙂"))
    }

    /// Input: the texts that can be typed, including a text of exactly the limit. Expected: `typeTextProblem`
    /// returns nil for each. Why: nil is what the decoder and the poster both use to decide that a text may
    /// be typed, so the limit is checked here as well.
    @Test("typeTextProblem accepts a plain text, a text outside ASCII and a text of the limit")
    func acceptsTypableTexts() {
        #expect(BarAction.typeTextProblem("Approve") == nil)
        #expect(BarAction.typeTextProblem("Grüße 你好 🙂") == nil)
        #expect(BarAction.typeTextProblem(Self.atTheLimit) == nil)
    }

    /// Input: each refused text of `refusedTexts()`. Expected: `typeTextProblem` returns a sentence for each,
    /// and the limit is 200 characters. Why: the rule is the one the decoder and the poster both follow, and
    /// a text of exactly the limit is allowed, so the limit itself is checked here.
    @Test("typeTextProblem refuses each text that cannot be typed, and the limit is 200 characters")
    func refusesUntypableTexts() {
        #expect(BarAction.typeTextLimit == 200)
        for entry in Self.refusedTexts() {
            #expect(BarAction.typeTextProblem(entry.text) != nil, "\(entry.name)")
        }
    }

    /// Input: each text of `functionKeyTexts()`, which holds one character of the function-key block
    /// U+F700 to U+F8FF, in its file form, plus `functionKeyRun`, a text of 200 copies of U+F728. Expected:
    /// `typeTextProblem` returns a sentence for each and each file form fails to decode. Why: macOS keeps
    /// U+F700 to U+F8FF for its own function keys, so such a character presses a key of its own instead of
    /// arriving as typed text, and U+F728 is the forward delete key: 200 of them would delete up to 200
    /// characters in the app in front. The rule and the decoder both accept them today, so these checks fail
    /// until the rule refuses the block. The wording of the refusal is not pinned here, only the refusal.
    @Test("typeTextProblem and the decoder refuse a function-key character")
    func refusesFunctionKeyCharacters() {
        for entry in Self.functionKeyTexts() {
            #expect(BarAction.typeTextProblem(entry.text) != nil, "\(entry.name)")
            #expect(decodingProblem(BarAction.self, entry.json) != nil, "\(entry.name)")
        }
        #expect(
            BarAction.typeTextProblem(Self.functionKeyRun) != nil,
            "200 copies of U+F728 were accepted by the rule"
        )
        #expect(
            decodingProblem(BarAction.self, Self.functionKeyRunFileForm) != nil,
            "a file holding 200 copies of U+F728 was read"
        )
    }

    /// Input: "ok" plus U+F6FF, and "ok" plus U+F900, the characters just below and just above the
    /// function-key block. Expected: `typeTextProblem` returns nil for both, so both are typed. Why: only
    /// U+F700 to U+F8FF belongs to the function keys, and this guard passes today and must keep passing
    /// after the fix, so the fix cannot refuse too much of the private use area.
    @Test("texts just outside the function-key block are still typed")
    func acceptsTextsJustOutsideTheFunctionKeyBlock() {
        #expect(BarAction.typeTextProblem("ok\u{F6FF}") == nil, "U+F6FF, just below the block")
        #expect(BarAction.typeTextProblem("ok\u{F900}") == nil, "U+F900, just above the block")
    }

    /// Input: a version 2 file whose one group holds the button
    /// `{"type":"button","id":"approve","title":"Approve","action":{"type":"typeText","text":"Approve"}}`.
    /// Expected: the file loads with no warning at all, the button's action is `.typeText("Approve")`, and
    /// the next save writes the same action, with its text, back into the file. Why: `type` and `text` are
    /// the keys this action uses, so the reader must read them and never warn about them. Today the
    /// reader does not know this action, so it warns about `text` and the button does not come back.
    @Test("a file with a typeText button loads with no warning and is written back with its text")
    func typeTextButtonIsReadAndWrittenBack() throws {
        let action = Self.fileForm("Approve")
        let button = #"{"type":"button","id":"approve","title":"Approve","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.configFile(items: button)))
        #expect(parsed.warnings.isEmpty)
        let item = try #require(parsed.config.groups.first?.items.first)
        #expect(item.title == "Approve")
        #expect(item.kind == .button(.typeText("Approve")))
        let bytes = try parsed.config.encoded()
        let written = try writtenAction(of: bytes)
        #expect(written["type"] as? String == "typeText")
        #expect(written["text"] as? String == "Approve")
        let again = try #require(WarningFixtures.parsedFile(bytes))
        #expect(again.warnings.isEmpty)
        let againItem = try #require(again.config.groups.first?.items.first)
        #expect(againItem.kind == .button(.typeText("Approve")))
    }
}
