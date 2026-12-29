import Foundation
import Testing

@testable import TouchbaraCore

/// The keys inside a group, an item, an action and the unused list. They are written from fixed keys,
/// so an unknown key there is not kept: the reader names it in one warning for the whole file.
@Suite("Unknown keys inside groups, items and actions")
struct ConfigReaderItemKeysTests {
    /// A version 2 file with one group that holds `items`, and the unused list `unused`, both as JSON text.
    private static func file(items: String, unused: String = "[]") -> String {
        #"{"version":2,"unused":\#(unused),"groups":[{"id":"coding","name":"Coding","items":[\#(items)]}]}"#
    }

    /// Input: a button whose openURL action has a key that action does not use. Expected: one groups warning,
    /// and no key kept. Why: the action is written from its fixed keys, so the key would be dropped on save,
    /// and the file says so.
    @Test("an unknown key inside a button action gets the one groups warning and is not kept")
    func unknownActionKeyIsNamed() throws {
        let action = #"{"type":"openURL","url":"https://example.com","extra":1}"#
        let item = #"{"type":"button","id":"web","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
        #expect(parsed.config.kept == .empty)
    }

    /// Input: an unused item with a key this version does not use. Expected: one groups warning and no key
    /// kept. Why: unused items are written from fixed keys too, so the same rule covers them.
    @Test("an unknown key inside an unused item gets the one groups warning")
    func unknownUnusedItemKeyIsNamed() throws {
        let unused = #"[{"type":"spacer","id":"gap","extra":true}]"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: "", unused: unused)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
        #expect(parsed.config.kept == .empty)
    }

    /// Input: one item of each kind, with the keys each kind uses: a keystroke button, a switch button, a
    /// toggle, a slider and a spacer. Expected: the file loads with no warning. Why: a key a kind uses is
    /// read and never named.
    @Test("the keys each item and action kind uses give no warning")
    func knownKeysGiveNoWarning() throws {
        let keystroke = #"{"type":"keystroke","keyCode":53,"modifiers":[]}"#
        let jump = #"{"type":"switchGroup","group":"coding"}"#
        let items = [
            #"{"type":"button","id":"keys","title":"Keys","symbol":"star","action":\#(keystroke)}"#,
            #"{"type":"button","id":"jump","action":\#(jump)}"#,
            #"{"type":"toggle","id":"awake","setting":"keepDisplayAwake"}"#,
            #"{"type":"slider","id":"volume","setting":"outputVolume"}"#,
            #"{"type":"spacer","id":"gap"}"#
        ].joined(separator: ",")
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: items)))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: a toggle with an action, which only a button has, and a spacer with a setting, which no spacer
    /// has. Expected: one groups warning for the file. Why: a key is unknown for the kind it sits in, not
    /// only for the whole item list.
    @Test("a key that belongs to another kind of item is named")
    func keyOfAnotherKindIsNamed() throws {
        let jump = #"{"type":"switchGroup","group":"coding"}"#
        let items = [
            #"{"type":"toggle","id":"awake","setting":"keepDisplayAwake","action":\#(jump)}"#,
            #"{"type":"spacer","id":"gap","setting":"outputVolume"}"#
        ].joined(separator: ",")
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: items)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
    }
}
