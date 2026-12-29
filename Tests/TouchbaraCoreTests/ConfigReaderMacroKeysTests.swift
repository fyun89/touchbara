import Foundation
import Testing

@testable import TouchbaraCore

/// The keys of the typeText action's `pressReturn` and of the steps action's `steps` key. The reader must
/// know them: a key it does not know is named in a warning and dropped on the next save, so a Press Return text or
/// a Run Steps button would lose its setting the first time the file is saved.
@Suite("Known keys of the typeText and steps actions")
struct ConfigReaderMacroKeysTests {
    /// A version 2 file with one group that holds `items`, as JSON text.
    private static func file(items: String) -> String {
        #"{"version":2,"unused":[],"groups":[{"id":"coding","name":"Coding","items":[\#(items)]}]}"#
    }

    /// Input: a button whose typeText action has `pressReturn`, the key that presses Return after the text.
    /// Expected: the file loads with no warning. Why: `pressReturn` is a key the action uses, so naming it would
    /// tell the user that a setting in use is unused.
    @Test("a typeText action with pressReturn gives no warning")
    func typeTextPressReturnGivesNoWarning() throws {
        let action = #"{"type":"typeText","text":"Approve","pressReturn":true}"#
        let item = #"{"type":"button","id":"approve","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: a button whose steps action holds one wait step. Expected: the file loads with no warning. Why:
    /// `steps` is a key the steps action uses, so a Run Steps button is not named as holding an unknown key.
    @Test("a steps action gives no warning")
    func stepsActionGivesNoWarning() throws {
        let action = #"{"type":"steps","steps":[{"type":"wait","ms":300}]}"#
        let item = #"{"type":"button","id":"macro","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: a typeText action with `pressReturn` and one key beside it that the action does not use. Expected: the
    /// one groups warning, and nothing else. Why: the known keys are a fixed list, so `pressReturn` does not hide a
    /// key that really is unknown.
    @Test("an unknown key beside pressReturn is still named")
    func unknownKeyBesidePressReturnIsNamed() throws {
        let action = #"{"type":"typeText","text":"Approve","pressReturn":true,"extra":1}"#
        let item = #"{"type":"button","id":"approve","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
    }

    /// Input: a steps action with one key beside `steps` that the action does not use. Expected: the one groups
    /// warning, and nothing else. Why: the steps action's keys are a fixed list, so `steps` does not hide a key
    /// that really is unknown.
    @Test("an unknown key beside steps is still named")
    func unknownKeyBesideStepsIsNamed() throws {
        let action = #"{"type":"steps","steps":[{"type":"wait","ms":300}],"extra":1}"#
        let item = #"{"type":"button","id":"macro","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
    }
}
