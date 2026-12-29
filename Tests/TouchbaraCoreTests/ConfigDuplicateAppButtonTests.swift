import Foundation
import Testing

@testable import TouchbaraCore

/// A group holds each app button once. A file that names the same app button twice in one group keeps the first copy,
/// skips each later copy with a warning, and reads the other items as written. The rule is per group: the same button
/// in two groups stays, and the Hidden list is read as it was before.
@Suite("Config file reader: a group keeps one copy of each app button")
struct ConfigDuplicateAppButtonTests {
    /// The file form of an app button that runs `button`, with an optional width in points.
    private static func appButton(id: String, button: String, width: Int? = nil) -> String {
        let widthKey = width.map { ",\"width\":\($0)" } ?? ""
        let action = #"{"type":"appCommand","button":"\#(button)"}"#
        return #"{"type":"button","id":"\#(id)","title":"\#(id)"\#(widthKey),"action":\#(action)}"#
    }

    /// The file form of one group: its id, its name and the items given as JSON text, in order.
    private static func group(id: String, name: String, items: [String]) -> String {
        let itemText = items.joined(separator: ",")
        return #"{"id":"\#(id)","name":"\#(name)","items":[\#(itemText)]}"#
    }

    /// A version 2 file with the groups, and the Hidden list, given as JSON text.
    private static func file(groups: [String], hidden: [String] = []) -> String {
        let groupText = groups.joined(separator: ",")
        let hiddenText = hidden.joined(separator: ",")
        return #"{"version":2,"unused":[\#(hiddenText)],"groups":[\#(groupText)]}"#
    }

    /// The items of the group named `name` in a parsed file, in their order. Empty when no group has that name.
    private static func items(named name: String, in parsed: ParsedConfig) -> [BarItem] {
        parsed.config.groups.first { $0.name == name }?.items ?? []
    }

    /// The warning for the copy `item` that the group named `group` skipped, because it already holds `button`.
    private static func skipped(item: String, button: String, group: String) -> ConfigWarning {
        let text =
            "group '\(group)' holds the app button '\(button)' more than once. "
            + "The item '\(item)' is not used. This run keeps the first copy."
        return ConfigWarning(field: "groups", message: text)
    }

    /// Input: the group Coding with two items for app.herdr.split-right, `split` and `split-again`. Expected: the group
    /// keeps `split` only, and one warning names the group, the button and the skipped item, and says that this run
    /// keeps the first copy. Why: a group never holds the same app button twice, so the later copy is skipped on load,
    /// and the warning says so in words the user can act on.
    @Test("two copies of one app button in one group keep the first and warn about the second")
    func twoCopiesKeepTheFirstAndWarn() throws {
        let copies = [
            Self.appButton(id: "split", button: "app.herdr.split-right"),
            Self.appButton(id: "split-again", button: "app.herdr.split-right")
        ]
        let json = Self.file(groups: [Self.group(id: "coding", name: "Coding", items: copies)])
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(Self.items(named: "Coding", in: parsed).map(\.id) == ["split"])
        let expected =
            "group 'Coding' holds the app button 'app.herdr.split-right' more than once. "
            + "The item 'split-again' is not used. This run keeps the first copy."
        #expect(parsed.warnings == [ConfigWarning(field: "groups", message: expected)])
    }

    /// Input: the group Coding with `split` at 120 points and `split-again` at 200 points, both for
    /// app.herdr.split-right. Expected: the group keeps `split` at its own 120 points, and the 200 points of the
    /// skipped copy are not used. Why: a kept copy keeps the width it was written with, so a later copy never
    /// changes it.
    @Test("the kept copy keeps its own width, and the skipped copy's width is not used")
    func keptCopyKeepsItsOwnWidth() throws {
        let copies = [
            Self.appButton(id: "split", button: "app.herdr.split-right", width: 120),
            Self.appButton(id: "split-again", button: "app.herdr.split-right", width: 200)
        ]
        let json = Self.file(groups: [Self.group(id: "coding", name: "Coding", items: copies)])
        let parsed = try #require(WarningFixtures.parsed(json))
        let kept = Self.items(named: "Coding", in: parsed)
        #expect(kept.map(\.id) == ["split"])
        #expect(kept.first?.explicitWidth == .fixed(120))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
    }

    /// Input: the group Coding with three items for app.herdr.split-right: `split`, `split-b` and `split-c`. Expected:
    /// the group keeps `split` only, and two warnings name the two skipped items. Why: each skipped copy is reported on
    /// its own, so the user sees every copy that was left out.
    @Test("three copies of one app button keep the first and warn about each later copy")
    func threeCopiesWarnAboutEachLaterCopy() throws {
        let copies = [
            Self.appButton(id: "split", button: "app.herdr.split-right"),
            Self.appButton(id: "split-b", button: "app.herdr.split-right"),
            Self.appButton(id: "split-c", button: "app.herdr.split-right")
        ]
        let json = Self.file(groups: [Self.group(id: "coding", name: "Coding", items: copies)])
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(Self.items(named: "Coding", in: parsed).map(\.id) == ["split"])
        let expected = [
            Self.skipped(item: "split-b", button: "app.herdr.split-right", group: "Coding"),
            Self.skipped(item: "split-c", button: "app.herdr.split-right", group: "Coding")
        ]
        #expect(WarningFixtures.sortedMessages(parsed.warnings) == WarningFixtures.sortedMessages(expected))
    }

    /// Input: the groups Coding and Herdr, each with app.herdr.split-right, at 120 and at 200 points. Expected: both
    /// groups keep their copy at their own width, and no warning is raised. Why: the rule is per group, so the same
    /// button in two groups is allowed, and each copy keeps its own width.
    @Test("the same app button in two groups stays in both, each at its own width, with no warning")
    func sameButtonInTwoGroupsStaysInBoth() throws {
        let json = Self.file(groups: [
            Self.group(
                id: "coding", name: "Coding",
                items: [Self.appButton(id: "split", button: "app.herdr.split-right", width: 120)]),
            Self.group(
                id: "herdr", name: "Herdr",
                items: [Self.appButton(id: "split", button: "app.herdr.split-right", width: 200)])
        ])
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(Self.items(named: "Coding", in: parsed).first?.explicitWidth == .fixed(120))
        #expect(Self.items(named: "Herdr", in: parsed).first?.explicitWidth == .fixed(200))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: the group Coding with app.herdr.split-right as `split` and app.herdr.split-down as `down`. Expected: both
    /// items are kept in order, and no warning is raised. Why: only a second copy of the same button is skipped, so two
    /// different buttons are never affected.
    @Test("two different app buttons in one group are both kept, with no warning")
    func differentButtonsAreBothKept() throws {
        let buttons = [
            Self.appButton(id: "split", button: "app.herdr.split-right"),
            Self.appButton(id: "down", button: "app.herdr.split-down")
        ]
        let json = Self.file(groups: [Self.group(id: "coding", name: "Coding", items: buttons)])
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(Self.items(named: "Coding", in: parsed).map(\.id) == ["split", "down"])
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: the group Coding with a spacer, a switch button, a toggle, a second spacer, and then a second copy of
    /// app.herdr.split-right after the first copy. Expected: the spacers, the switch button and the toggle keep their
    /// places, the first copy is kept, and only the second copy is skipped. Why: an item that is not an app button is
    /// never a repeat, so the rule leaves it alone.
    @Test("spacers and other items keep their place, and only the repeated app button is skipped")
    func spacersAndOtherItemsAreNotAffected() throws {
        let items = [
            #"{"type":"spacer","id":"gap-a"}"#,
            Self.appButton(id: "split", button: "app.herdr.split-right"),
            #"{"type":"button","id":"herdr","title":"Herdr","action":{"type":"switchGroup","group":"herdr"}}"#,
            #"{"type":"toggle","id":"awake","setting":"keepDisplayAwake"}"#,
            #"{"type":"spacer","id":"gap-b"}"#,
            Self.appButton(id: "split-again", button: "app.herdr.split-right")
        ]
        let json = Self.file(groups: [Self.group(id: "coding", name: "Coding", items: items)])
        let parsed = try #require(WarningFixtures.parsed(json))
        let kept = ["gap-a", "split", "herdr", "awake", "gap-b"]
        #expect(Self.items(named: "Coding", in: parsed).map(\.id) == kept)
        let expected = [Self.skipped(item: "split-again", button: "app.herdr.split-right", group: "Coding")]
        #expect(parsed.warnings == expected)
    }

    /// Input: the group Coding with app.herdr.split-right as `split`, and a Hidden list that holds the same button
    /// twice, as `hidden-split` and `hidden-split-b`. Expected: the group keeps `split`, the Hidden list keeps both
    /// copies in the order they were written, and no warning is raised. Why: the rule is per group and the Hidden
    /// list is not a group, so its items are read as they were before this rule.
    @Test("the Hidden list keeps its copies, and they are not checked against the groups")
    func hiddenListIsNotChecked() throws {
        let hidden = [
            Self.appButton(id: "hidden-split", button: "app.herdr.split-right"),
            Self.appButton(id: "hidden-split-b", button: "app.herdr.split-right")
        ]
        let copy = Self.appButton(id: "split", button: "app.herdr.split-right")
        let json = Self.file(
            groups: [Self.group(id: "coding", name: "Coding", items: [copy])], hidden: hidden)
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(Self.items(named: "Coding", in: parsed).map(\.id) == ["split"])
        #expect(parsed.config.unused.map(\.id) == ["hidden-split", "hidden-split-b"])
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: the group Coding with two items that both have the id `split`, both for app.herdr.split-right.
    /// Expected: the file is unusable, and its reason names the repeated id. Why: a repeated id is a structural
    /// error, and the copy rule runs only on a file that passes that check, so two items with one id never load
    /// with a warning.
    @Test("two items with one id, both the same app button, still make the file unusable")
    func sameIDStillMakesTheFileUnusable() throws {
        let copies = [
            Self.appButton(id: "split", button: "app.herdr.split-right"),
            Self.appButton(id: "split", button: "app.herdr.split-right")
        ]
        let json = Self.file(groups: [Self.group(id: "coding", name: "Coding", items: copies)])
        guard case .unusable(let message) = ConfigParser.parse(Data(json.utf8)) else {
            Issue.record("two items with one id were read as a usable file")
            return
        }
        #expect(message == "group 'coding' has two items with the id 'split'")
    }

    /// Input: a config file on disk whose group Coding holds app.herdr.split-right twice. Expected: loading it gives a
    /// usable file with the first copy and the warning, and the bytes of the file on disk are the same after the load.
    /// Why: loading only reads, so the file is left as it was, and the skipped copy is skipped for this run alone.
    @Test("loading a file with a repeated app button does not rewrite the file")
    func loadingDoesNotRewriteTheFile() throws {
        let copies = [
            Self.appButton(id: "split", button: "app.herdr.split-right"),
            Self.appButton(id: "split-again", button: "app.herdr.split-right")
        ]
        let bytes = Data(Self.file(groups: [Self.group(id: "coding", name: "Coding", items: copies)]).utf8)
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try bytes.write(to: file)
            guard case .loadedWithWarnings(let parsed) = ConfigStore(fileURL: file).report().result else {
                Issue.record("the file with a repeated app button was not read as a file with warnings")
                return
            }
            #expect(Self.items(named: "Coding", in: parsed).map(\.id) == ["split"])
            #expect(try Data(contentsOf: file) == bytes)
        }
    }
}
