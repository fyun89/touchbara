import Foundation
import Testing

@testable import TouchbaraCore

/// File text that reaches a notice or a menu line is cut to its first 40 characters, then "...".
/// Each test reads one source with a value of 10,000 characters and expects only the cut in the
/// message. Why: a long value in a hand-edited file must not fill the menu or the lock screen, and
/// a URL can carry a token that must not show in full.
@Suite("File text in notices is cut")
struct ConfigEchoBoundTests {
    /// Ten thousand `x` characters, the long value that each test reads.
    static let long = String(repeating: "x", count: 10_000)

    /// The first 40 characters of `x`, then "...": the cut of `long`.
    static let cut = String(repeating: "x", count: 40) + "..."

    /// Input: a top-level key of 10,000 characters that this version does not use, and the same key
    /// inside `bar`. Expected: each warning names the key cut to 40 characters, and its field is cut
    /// the same way. Why: a kept key's name reaches the menu and the notice.
    @Test("a 10,000-character kept key gives a warning of bounded length, at the top and inside bar")
    func longKeptKeyNameIsCut() {
        let sentence = "is not a setting this version knows. It is kept as it is and not used."
        let top = ConfigFixtures.warnings(ConfigFixtures.parse(#"{"version":2,"\#(Self.long)":1}"#))
        #expect(top.map(\.field) == [Self.cut])
        #expect(top.map(\.message) == ["\(Self.cut) \(sentence)"])
        let bar = ConfigFixtures.warnings(ConfigFixtures.parse(#"{"version":2,"bar":{"\#(Self.long)":1}}"#))
        #expect(bar.map(\.field) == ["bar.\(Self.cut)"])
        #expect(bar.map(\.message) == ["bar.\(Self.cut) \(sentence)"])
    }

    /// Input: an unused item whose type is 10,000 characters long. Expected: the reason names the type
    /// cut to 40 characters, and the notice body stays under 200 characters. Why: the reason is shown
    /// in the notice.
    @Test("a 10,000-character item type gives an unusable reason of bounded length")
    func longItemTypeIsCut() throws {
        let item = #"{"id":"b","type":"\#(Self.long)"}"#
        try expectBoundedRefusal(file(unused: item), reason: "unknown item type '\(Self.cut)'")
    }

    /// Input: a button whose action type is 10,000 characters long. Expected: the reason names the
    /// action type cut to 40 characters. Why: the reason is shown in the notice.
    @Test("a 10,000-character action type gives an unusable reason of bounded length")
    func longActionTypeIsCut() throws {
        let action = #"{"type":"\#(Self.long)"}"#
        try expectBoundedRefusal(file(unused: button(action)), reason: "unknown action type '\(Self.cut)'")
    }

    /// Input: an openURL button whose URL starts with "ht tp://" and is 10,000 characters long, so
    /// the URL is not valid. Expected: the reason names the URL cut to 40 characters, which is the 8
    /// characters of "ht tp://" and 32 `x`. Why: a URL can carry a token, so only its start is shown
    @Test("a 10,000-character URL that is not valid gives an unusable reason of bounded length")
    func longInvalidURLIsCut() throws {
        let action = #"{"type":"openURL","url":"ht tp://\#(Self.long)"}"#
        let cut = "ht tp://" + String(repeating: "x", count: 32) + "..."
        let json = file(unused: button(action))
        try expectBoundedRefusal(json, reason: "url is not a valid URL: '\(cut)'")
    }

    /// Input: an openURL button whose URL is 10,000 characters long and ends in `.sh`, so the file
    /// would run when opened. Expected: the reason names the URL cut to 40 characters, which is the
    /// 20 characters of "https://example.com/" and 20 `x`. Why: the URL can carry a token, so only
    /// its start is shown.
    @Test("a 10,000-character script URL gives an unusable reason of bounded length")
    func longScriptURLIsCut() throws {
        let action = #"{"type":"openURL","url":"https://example.com/\#(Self.long).sh"}"#
        let cut = "https://example.com/" + String(repeating: "x", count: 20) + "..."
        let json = file(unused: button(action))
        try expectBoundedRefusal(json, reason: "openURL cannot open a script: '\(cut)'")
    }

    /// Input: a media key button whose key name is 10,000 characters long, so no media key has that
    /// name. Expected: the reason names the key cut to 40 characters. Why: an unknown name from the
    /// file reaches the reason for every name that the coding helper reads.
    @Test("a 10,000-character media key name gives an unusable reason of bounded length")
    func longUnknownNameIsCut() throws {
        let action = #"{"type":"mediaKey","key":"\#(Self.long)"}"#
        let json = file(unused: button(action))
        try expectBoundedRefusal(json, reason: "unknown media key '\(Self.cut)'")
    }

    /// A file whose only unused item is `item`, as JSON text.
    private func file(unused item: String) -> String {
        #"{"version":2,"unused":[\#(item)]}"#
    }

    /// A button item whose action is `action`, as JSON text.
    private func button(_ action: String) -> String {
        #"{"id":"b","type":"button","action":\#(action)}"#
    }

    /// Reads `json`, which must be refused, and checks the reason and the notice body for it. Input:
    /// a refused file. Expected: the reason is `expected`, shorter than 150 characters, and its notice
    /// body is shorter than 200. Why: every refusal reaches a notice, so its length is bounded.
    private func expectBoundedRefusal(_ json: String, reason expected: String) throws {
        let reason = try #require(ConfigFixtures.reason(ConfigFixtures.parse(json)))
        #expect(reason == expected)
        #expect(reason.count < 150)
        let body = ConfigNotice(issue: .unusable(reason: reason), fileName: "config.json").body
        #expect(body.count < 200)
    }
}
