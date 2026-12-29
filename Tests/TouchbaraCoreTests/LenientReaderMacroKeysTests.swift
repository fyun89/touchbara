import Testing

@testable import TouchbaraCore

/// The known key `worksIn` of a button, and the known keys of each step of a Run Steps action. A file that holds
/// them loads clean. The list reaches the loaded item for Type Text and Run Steps, and no other action reads it. An
/// unknown key inside a step is named by the groups warning.
@Suite("Known key of the Works in list")
struct LenientReaderMacroKeysTests {
    /// A version 2 file with one group that holds `items`, as JSON text.
    private static func file(items: String) -> String {
        #"{"version":2,"unused":[],"groups":[{"id":"coding","name":"Coding","items":[\#(items)]}]}"#
    }

    /// A Run Steps button, as JSON text, whose steps action holds `steps`: a comma-separated list of step objects.
    private static func runStepsButton(_ steps: String) -> String {
        #"{"type":"button","id":"run","action":{"type":"steps","steps":[\#(steps)]}}"#
    }

    /// The one warning that names the groups, items and steps which hold a key this version does not use.
    private static let groupsMessage =
        "groups and items have keys this version does not know. They are not kept, so the next save drops them."

    /// One row of the table of steps: a name for the case, and the step as JSON text.
    private struct StepRow {
        let name: String
        let json: String
    }

    /// Input: a Type Text button with the list Terminal. Expected: the file loads with no warning. Why: `worksIn` is a
    /// key the button uses, so naming it would tell the user that a setting in use is unknown.
    @Test("a Type Text button with a Works in list gives no warning")
    func typeTextWithListGivesNoWarning() throws {
        let item =
            #"{"type":"button","id":"approve","action":{"type":"typeText","text":"Approve"},"#
            + #""worksIn":["com.apple.Terminal"]}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: a Run Steps button with one Wait step and the list Terminal. Expected: the file loads with no warning.
    /// Why: a Run Steps button is restricted by the same key as a Type Text button.
    @Test("a Run Steps button with a Works in list gives no warning")
    func runStepsWithListGivesNoWarning() throws {
        let item =
            #"{"type":"button","id":"run","action":{"type":"steps","steps":[{"type":"wait","ms":300}]},"#
            + #""worksIn":["com.apple.Terminal"]}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: a keystroke button with the list Terminal, which the keystroke never uses. Expected: the file loads with
    /// no warning. Why: the list is read and ignored for an action that is not a macro, and a warning would call an
    /// unused setting unknown.
    @Test("a keystroke button with a Works in list gives no warning")
    func keystrokeWithListGivesNoWarning() throws {
        let item =
            #"{"type":"button","id":"enter","action":{"type":"keystroke","keyCode":36,"modifiers":[]},"#
            + #""worksIn":["com.apple.Terminal"]}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: a Type Text button with the list Terminal, then VS Code. Expected: the loaded item holds the list in file
    /// order. Why: the list must reach the loaded document, or the press rule would have no restriction to check.
    @Test("the list reaches the loaded item in file order")
    func listReachesTheLoadedItem() throws {
        let item =
            #"{"type":"button","id":"approve","action":{"type":"typeText","text":"Approve"},"#
            + #""worksIn":["com.apple.Terminal","com.microsoft.VSCode"]}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        let group = try #require(GroupID("coding"))
        let items = try #require(parsed.config.items(for: group))
        #expect(items.first?.worksIn == ["com.apple.Terminal", "com.microsoft.VSCode"])
    }

    /// Input: a Run Steps button with one wait step written with `milliseconds`, a key a wait step does not use (its
    /// key is `ms`). Expected: the file loads with one warning, the groups warning, and nothing else. Why: the key is
    /// not used, so the next save drops it, and the user is told before that happens.
    @Test("a wait step with an unknown key is named by the groups warning")
    func waitStepWithUnknownKeyIsNamed() throws {
        let item = Self.runStepsButton(#"{"type":"wait","milliseconds":2000}"#)
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
        #expect(WarningFixtures.sortedMessages(parsed.warnings) == [Self.groupsMessage])
    }

    /// Input: a Run Steps button whose one step of each kind holds a key that kind does not use: a `key` beside a
    /// keystroke, a Return flag beside a typed text, a `title` beside an address and a `note` beside a wait. Expected:
    /// each file loads with one warning, the groups warning. Why: each kind has its own keys, so a key outside them is
    /// named rather than read as a default.
    @Test("an unknown key inside each kind of step is named by the groups warning")
    func unknownKeyInsideEachStepKindIsNamed() throws {
        let rows = [
            StepRow(
                name: "keystroke", json: #"{"type":"keystroke","keyCode":36,"modifiers":[],"key":"return"}"#),
            StepRow(name: "typeText", json: #"{"type":"typeText","text":"Run tests","pressReturn":true}"#),
            StepRow(
                name: "openURL", json: #"{"type":"openURL","url":"https://example.com","title":"Example"}"#),
            StepRow(name: "wait", json: #"{"type":"wait","ms":300,"note":"pause"}"#)
        ]
        for row in rows {
            let parsed = try #require(WarningFixtures.parsed(Self.file(items: Self.runStepsButton(row.json))))
            #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"], "\(row.name)")
            #expect(WarningFixtures.sortedMessages(parsed.warnings) == [Self.groupsMessage], "\(row.name)")
        }
    }

    /// Input: a Run Steps button with one step of each kind, each holding only the keys its kind uses. Expected: the
    /// file loads with no warning. Why: the app writes only these keys, so a file it wrote must never be named.
    @Test("a clean step of each kind gives no warning")
    func cleanStepOfEachKindGivesNoWarning() throws {
        let steps = [
            #"{"type":"keystroke","keyCode":36,"modifiers":[]}"#,
            #"{"type":"typeText","text":"Run tests"}"#,
            #"{"type":"openURL","url":"https://example.com"}"#,
            #"{"type":"wait","ms":300}"#
        ].joined(separator: ",")
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: Self.runStepsButton(steps))))
        #expect(parsed.warnings.isEmpty)
    }
}
