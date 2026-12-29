import Foundation
import Testing

@testable import TouchbaraCore

/// The `appCommand` action in its file form, `{"type":"appCommand","button":"app.herdr.split-right"}`. The file names
/// only the button. The command it runs comes from Touchbara's own table, so a hand edit cannot change what runs.
@Suite("App command action JSON")
struct BarAppCommandCodingTests {
    /// The action every test writes down: the split button of Herdr.
    private static let split = BarAction.appCommand(button: "app.herdr.split-right")

    /// The config file that holds one group with the items given as JSON text.
    private static func configFile(items: String) -> String {
        #"{"version":2,"unused":[],"groups":[{"id":"coding","name":"Coding","items":[\#(items)]}]}"#
    }

    /// Input: the action appCommand for the button app.herdr.split-right. Expected: the text is an object with
    /// exactly two keys, `type` with the value appCommand and `button`, and decoding that text gives the same action
    /// back. Why: the config holds this form, so a save must write back what the reader read, with no other keys.
    @Test("an appCommand action is written as its type and button and reads back equal")
    func writesAndReadsBackTheFileForm() throws {
        let text = try encodeJSON(Self.split)
        let written = try decodeJSON(JSONValue.self, text)
        let expected = JSONValue.object([
            "type": .string("appCommand"), "button": .string("app.herdr.split-right")
        ])
        #expect(written == expected)
        #expect(try decodeJSON(BarAction.self, text) == Self.split)
    }

    /// Input: the readable form {"type":"appCommand","button":"app.herdr.split-right"}. Expected: the action
    /// appCommand with that button. Why: this is the form a person writes by hand, and the reader takes it as written.
    @Test("an appCommand action decodes from its readable form")
    func decodesTheReadableForm() throws {
        let json = #"{"type":"appCommand","button":"app.herdr.split-right"}"#
        #expect(try decodeJSON(BarAction.self, json) == Self.split)
    }

    /// Input: {"type":"appCommand","button":""}, a button id that is empty. Expected: the decode is refused with the
    /// reason "an appCommand needs a button id". Why: an empty id names no button at all, so there is nothing to run.
    @Test("an appCommand action with an empty button id is refused with its reason")
    func emptyButtonIsRefused() {
        let problem = decodingProblem(BarAction.self, #"{"type":"appCommand","button":""}"#)
        #expect(problem == "an appCommand needs a button id")
    }

    /// Input: {"type":"appCommand"}, an appCommand action with no button key. Expected: the decode fails with a
    /// missing key error for `button`. Why: an action with no button has nothing to name, so the file is refused for
    /// the missing value, as it is for any action that lacks one.
    @Test("an appCommand action without a button is refused and names the missing key")
    func missingButtonIsRefused() {
        do {
            _ = try decodeJSON(BarAction.self, #"{"type":"appCommand"}"#)
            Issue.record("an appCommand action with no button was read")
        } catch DecodingError.keyNotFound(let key, _) {
            #expect(key.stringValue == "button")
        } catch {
            Issue.record("a missing button failed with \(error), not with a missing button key")
        }
    }

    /// Input: {"type":"appCommand","button":5}, a button id that is a number. Expected: the decode fails with a type
    /// mismatch at the key `button`. Why: a number cannot name a button, so it is refused like any value of the
    /// wrong kind.
    @Test("an appCommand action whose button is not text is refused at the button key")
    func nonTextButtonIsRefused() {
        do {
            _ = try decodeJSON(BarAction.self, #"{"type":"appCommand","button":5}"#)
            Issue.record("an appCommand action with a numeric button was read")
        } catch DecodingError.typeMismatch(_, let context) {
            #expect(context.codingPath.last?.stringValue == "button")
        } catch {
            Issue.record("a numeric button failed with \(error), not with a type mismatch at the button key")
        }
    }

    /// Input: the ids app.herdr.missing (no such button), app.chrome.back (a Chrome button), "Split Right" (a title)
    /// and send:hi (text that is not an id). Expected: each reads as an appCommand with that id, unchanged, and none
    /// is refused. Why: an id that names no command loads as it was written, and a later check finds no command for
    /// it, so a stale or hand-typed id never makes the whole config unreadable.
    @Test("an unknown button id loads as it was written and is never refused")
    func unknownButtonIDsLoadAsWritten() throws {
        for id in ["app.herdr.missing", "app.chrome.back", "Split Right", "send:hi"] {
            let json = #"{"type":"appCommand","button":"\#(id)"}"#
            #expect(
                try decodeJSON(BarAction.self, json) == .appCommand(button: id),
                "'\(id)' must load as written")
        }
    }

    /// Input: a group that holds the item app.herdr.split-right, a button whose id is the preset's id and whose
    /// action is appCommand for that same id. Expected: the file loads with no warning, the item is a button with the
    /// action appCommand for app.herdr.split-right, and the next save writes the same action back with no warning.
    /// Why: ids that start with "app." are the presets' own ids, and the reader must neither refuse nor warn.
    @Test("a placed app command item loads with no warning and is written back")
    func placedItemIsReadAndWrittenBack() throws {
        let action = #"{"type":"appCommand","button":"app.herdr.split-right"}"#
        let button =
            #"{"type":"button","id":"app.herdr.split-right","title":"Split Right","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.configFile(items: button)))
        #expect(parsed.warnings.isEmpty)
        let item = try #require(parsed.config.groups.first?.items.first)
        #expect(item.id == "app.herdr.split-right")
        #expect(item.kind == .button(.appCommand(button: "app.herdr.split-right")))
        let bytes = try parsed.config.encoded()
        let again = try #require(WarningFixtures.parsedFile(bytes))
        #expect(again.warnings.isEmpty)
        let againItem = try #require(again.config.groups.first?.items.first)
        #expect(againItem.kind == .button(.appCommand(button: "app.herdr.split-right")))
    }

    /// Input: an appCommand action with an extra key "app" beside type and button. Expected: the action is still
    /// appCommand for the same button, and the one warning names the groups and items, saying the next save drops
    /// the extra key. Why: an extra key must never change what the button runs, and the user is told it is dropped.
    @Test("an extra key on an appCommand action is warned about and does not change the action")
    func extraKeyIsWarnedAndIgnored() throws {
        let action = #"{"type":"appCommand","button":"app.herdr.split-right","app":"herdr"}"#
        let button = #"{"type":"button","id":"split","title":"Split","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.configFile(items: button)))
        let item = try #require(parsed.config.groups.first?.items.first)
        #expect(item.kind == .button(.appCommand(button: "app.herdr.split-right")))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
        let message =
            "groups and items have keys this version does not know. "
            + "They are not kept, so the next save drops them."
        #expect(WarningFixtures.sortedMessages(parsed.warnings) == [message])
    }
}
