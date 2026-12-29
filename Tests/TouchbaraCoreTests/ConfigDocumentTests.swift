import Foundation
import Testing

@testable import TouchbaraCore

@Suite("Config file writer (version 2)")
struct ConfigDocumentTests {
    /// The written file as a JSON object, so the tests read keys and values rather than the layout of the text.
    static func object(_ document: ConfigDocument) throws -> [String: Any] {
        let parsed = try JSONSerialization.jsonObject(with: try document.encoded())
        return try #require(parsed as? [String: Any])
    }

    /// The written file as text, for the checks on the order of keys.
    static func text(_ document: ConfigDocument) throws -> String {
        let data = try document.encoded()
        return try #require(String(data: data, encoding: .utf8))
    }

    /// True when the first occurrence of each key in `text` comes after the first occurrence of the key before it.
    static func inOrder(_ keys: [String], in text: String) throws -> Bool {
        let positions = try keys.map { try #require(text.range(of: $0)).lowerBound }
        return positions == positions.sorted()
    }

    /// Input: the defaults. Expected: `version` is the whole number 2. Why: the version tells every reader which
    /// format the file is in.
    @Test("the written version is the whole number 2")
    func writesVersionTwo() throws {
        let object = try Self.object(ConfigDocument.defaults)
        #expect(object["version"] as? Int == 2)
    }

    /// Input: the defaults. Expected: exactly the keys bar, appearance, groups, integrations, unused and version.
    /// Why: every save writes every section, so no section is left out by omission.
    @Test("every save writes all six top level keys")
    func writesEverySection() throws {
        let object = try Self.object(ConfigDocument.defaults)
        #expect(Set(object.keys) == ["appearance", "bar", "groups", "integrations", "unused", "version"])
    }

    /// Input: the defaults. Expected: the top level keys appear in alphabetical order in the text. Why: sorted keys
    /// make the file easy to read and stable to diff.
    @Test("top level keys are written in alphabetical order")
    func writesTopLevelKeysSorted() throws {
        let text = try Self.text(ConfigDocument.defaults)
        let keys = ["appearance", "bar", "groups", "integrations", "unused", "version"].map { "\"\($0)\"" }
        #expect(try Self.inOrder(keys, in: text))
    }

    /// Input: one empty group named Coding. Expected: its keys appear in the order id, items, name, symbol. Why:
    /// sorted keys apply inside each group too, not only at the top of the file.
    @Test("keys inside a group are written in alphabetical order")
    func writesGroupKeysSorted() throws {
        let group = BarGroup(id: ConfigFixtures.coding, name: "Coding", items: [])
        let text = try Self.text(ConfigDocument(groups: [group]))
        let keys = ["id", "items", "name", "symbol"].map { "\"\($0)\"" }
        #expect(try Self.inOrder(keys, in: text))
    }

    /// Input: the defaults, which have no unused items. Expected: `"unused": []`. Why: an empty list is written, so
    /// the file is complete on every save.
    @Test("an empty unused list is written as an empty array")
    func writesEmptyUnusedList() throws {
        let object = try Self.object(ConfigDocument.defaults)
        #expect((object["unused"] as? [Any])?.isEmpty == true)
    }

    /// Input: the defaults. Expected: `"integrations": {}`. Why: the section is reserved for the Integrations tab and
    /// is written now, so a later file has it without a version change.
    @Test("the reserved integrations section is written as an empty object")
    func writesEmptyIntegrations() throws {
        let object = try Self.object(ConfigDocument.defaults)
        #expect((object["integrations"] as? [String: Any])?.isEmpty == true)
    }

    /// Input: the default appearance, which has no tint. Expected: `appearance` holds style, classic (exactly colour
    /// and opacity), glass (exactly tint, with `"tint": null`) and labels. Why: every save writes the appearance in
    /// full, the glass has no opacity key, and a missing tint is written as null rather than left out.
    @Test("appearance is written in full; the glass holds only a tint, null when none")
    func writesAppearanceInFull() throws {
        let object = try Self.object(ConfigDocument.defaults)
        let appearance = try #require(object["appearance"] as? [String: Any])
        #expect(appearance["style"] as? String == "classic")
        #expect(appearance["labels"] as? Bool == true)
        let classic = try #require(appearance["classic"] as? [String: Any])
        #expect(classic["color"] as? String == "#000000")
        #expect(classic["opacity"] as? Double == 1)
        #expect(Set(classic.keys) == ["color", "opacity"])
        let glass = try #require(appearance["glass"] as? [String: Any])
        #expect(glass["tint"] is NSNull)
        #expect(Set(glass.keys) == ["tint"])
    }

    /// Input: the defaults, whose bar height is 40 points. Expected: `"bar": {"height": 40}`. Why: the bar section
    /// holds the height in points.
    @Test("the bar height is written in points inside the bar section")
    func writesBarHeight() throws {
        let object = try Self.object(ConfigDocument.defaults)
        let bar = try #require(object["bar"] as? [String: Any])
        #expect(bar["height"] as? Int == 40)
    }

    /// Input: a group whose only item is a button that switches to media-keys. Expected: a button whose action is
    /// `{"type": "switchGroup", "group": "media-keys"}`. Why: this is the version 2 action for a jump to one
    /// group.
    @Test("a switchGroup button is written as a button with a switchGroup action")
    func writesSwitchGroupAction() throws {
        let jump = BarItem(
            id: "to-media", kind: .button(.switchGroup(ConfigFixtures.mediaKeys)), title: "Media")
        let group = BarGroup(id: ConfigFixtures.coding, name: "Coding", items: [jump])
        let object = try Self.object(ConfigDocument(groups: [group]))
        let groups = try #require(object["groups"] as? [[String: Any]])
        let firstGroup = try #require(groups.first)
        let items = try #require(firstGroup["items"] as? [[String: Any]])
        let written = try #require(items.first)
        #expect(written["type"] as? String == "button")
        let action = try #require(written["action"] as? [String: Any])
        #expect(action["type"] as? String == "switchGroup")
        #expect(action["group"] as? String == "media-keys")
    }

    /// Input: the defaults. Expected: the groups are Function Keys (keyboard icon) and Media Keys (music.note icon),
    /// the bar is 40 points, the appearance is the default one and no item is unused. Why: a fresh or set-aside file
    /// shows the bar as it is today, with the names and icons of the two prebuilt groups.
    @Test("the defaults are the two prebuilt groups with their names and icons")
    func defaultsAreThePrebuiltGroups() {
        let defaults = ConfigDocument.defaults
        #expect(defaults.barHeight == 40)
        #expect(defaults.appearance == Appearance.defaults)
        #expect(defaults.unused.isEmpty)
        #expect(defaults.groups.map(\.id) == [ConfigFixtures.functionKeys, ConfigFixtures.mediaKeys])
        #expect(defaults.groups.map(\.name) == ["Function Keys", "Media Keys"])
        #expect(defaults.groups.map(\.symbol) == ["keyboard", "music.note"])
    }

    /// Input: the defaults. Expected: reading the written bytes gives the defaults back. Why: the writer and the reader
    /// agree on every section.
    @Test("the defaults survive a write and a read")
    func defaultsRoundTrip() throws {
        let data = try ConfigDocument.defaults.encoded()
        #expect(ConfigParser.parse(data) == .document(ConfigDocument.defaults))
    }

    /// Input: a classic bar in #1E90FF at opacity 0.5 with labels off, and the reserved integrations object. Expected:
    /// the read document equals the written one. Why: a colour or an opacity that does not survive the round trip
    /// makes an unchanged Edit Bar draft look changed, and so gets written. Integrations has no members
    /// yet, so only its presence is written and read.
    @Test("a non-default colour, opacity and label setting survive a write and a read")
    func classicAppearanceRoundTrips() throws {
        var document = ConfigDocument.defaults
        let blue = HexColor(red: 30, green: 144, blue: 255)
        document.appearance = Appearance(
            style: .classic, classicColor: blue, classicOpacity: 0.5, glassTint: nil, labels: false)
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }

    /// Input: the glass style with tint #FF8800, and a classic colour and opacity that are not in use. Expected: the
    /// read document equals the written one. Why: both branches of the appearance are kept, so a save never drops
    /// the one that is not in use.
    @Test("a glass appearance with a tint survives a write and a read")
    func glassAppearanceRoundTrips() throws {
        var document = ConfigDocument.defaults
        let blue = HexColor(red: 30, green: 144, blue: 255)
        let orange = HexColor(red: 255, green: 136, blue: 0)
        document.appearance = Appearance(
            style: .glass, classicColor: blue, classicOpacity: 0.5, glassTint: orange, labels: true)
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }

    /// Input: one group holding each kind of item (a keystroke with modifiers, a button with a width, an openURL, a
    /// media key, a flag toggle, a flexible slider, a fixed spacer and a switchGroup), and an unused list that
    /// repeats the id of a group item. Expected: the read document equals the written one. Why: every kind of item
    /// comes back unchanged, and unused may repeat ids.
    @Test("every kind of item survives a write and a read")
    func everyItemKindRoundTrips() throws {
        let esc = BarItem(id: "esc", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc")
        let copy = BarItem(
            id: "copy", kind: .button(.keystroke(keyCode: 8, modifiers: [.command, .shift])),
            title: "Copy", symbol: "doc.on.doc", width: .fixed(82))
        let play = BarItem(id: "play", kind: .button(.mediaKey(.playPause)), symbol: "playpause.fill")
        let safariURL = URL(string: "file:///Applications/Safari.app")!
        let safari = BarItem(id: "safari", kind: .button(.openURL(safariURL)), title: "Safari")
        let awake = BarItem(id: "awake", kind: .toggle(.keepDisplayAwake), title: "Awake", symbol: "sun.max")
        let volume = BarItem(
            id: "volume", kind: .slider(.outputVolume), width: .flexible(minimum: 120, preferred: 240))
        let gap = BarItem(id: "gap", kind: .spacer, width: .fixed(60))
        let jump = BarItem(
            id: "to-media", kind: .button(.switchGroup(ConfigFixtures.mediaKeys)), title: "Media")
        let stray = BarItem(
            id: "to-media", kind: .button(.switchGroup(ConfigFixtures.coding)), symbol: "star")
        let firstHalf: [BarItem] = [esc, copy, play, safari]
        let secondHalf: [BarItem] = [awake, volume, gap, jump]
        let unused: [BarItem] = [gap, stray]
        let group = BarGroup(id: ConfigFixtures.coding, name: "Coding", items: firstHalf + secondHalf)
        let document = ConfigDocument(groups: [group], unused: unused)
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }

    /// Input: a switchGroup button with a fixed width of 82 points, and one with a flexible width of minimum 120 and
    /// preferred 240. Expected: the read document equals the written one. Why: a width set on a switchGroup button must
    /// survive a save, or it resets to Auto with no error.
    @Test("a switchGroup width, fixed or flexible, survives a write and a read")
    func switchGroupWidthsRoundTrip() throws {
        let fixed = BarItem(
            id: "fixed", kind: .button(.switchGroup(ConfigFixtures.mediaKeys)), title: "Media",
            width: .fixed(82))
        let flexible = BarItem(
            id: "flexible", kind: .button(.switchGroup(ConfigFixtures.coding)), title: "Work",
            width: .flexible(minimum: 120, preferred: 240))
        let group = BarGroup(id: ConfigFixtures.coding, name: "Coding", items: [fixed, flexible])
        let document = ConfigDocument(groups: [group])
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }

    /// Input: the same document written twice. Expected: identical bytes. Why: a stable byte order keeps the file
    /// easy to diff and makes a "nothing changed" check reliable (sorted keys).
    @Test("writing the same document twice gives the same bytes")
    func writingIsDeterministic() throws {
        let first = try ConfigDocument.defaults.encoded()
        let second = try ConfigDocument.defaults.encoded()
        #expect(first == second)
    }

    /// Input: bar heights 100 and 5 points given to the initializer. Expected: 60 and 30. Why: every document keeps
    /// the bar height inside the allowed range, however it is built (the clamp stays from version 1).
    @Test("a document built with a height outside 30 to 60 keeps the nearest end")
    func initializerClampsTheHeight() {
        #expect(ConfigDocument(barHeight: 100, groups: []).barHeight == 60)
        #expect(ConfigDocument(barHeight: 5, groups: []).barHeight == 30)
    }
}

/// The rules a document keeps to be written. `encoded()` refuses what the reader would refuse, with the reader's own
/// plain reason, so a file this app saves is always one the reader reads.
@Suite("Refusals when writing the version 2 file")
struct ConfigDocumentRefusalTests {
    /// The reason `encoded()` refuses `document`, or nil when it writes it. The reason is read as the error's
    /// localized text, so a missing refusal fails as a wrong answer rather than as a compile error.
    static func refusal(_ document: ConfigDocument) -> String? {
        do {
            _ = try document.encoded()
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// A group with the given id, name and items. The tests pass literal ids that are valid.
    static func group(_ id: String, _ name: String, items: [BarItem] = []) -> BarGroup {
        BarGroup(id: GroupID(id)!, name: name, items: items)
    }

    /// A document with one group named Coding that holds `items`.
    static func document(items: [BarItem]) -> ConfigDocument {
        ConfigDocument(groups: [group("coding", "Coding", items: items)])
    }

    /// A document with one group named Coding and the classic opacity `opacity`.
    static func document(opacity: Double) -> ConfigDocument {
        let appearance = Appearance(
            style: .classic, classicColor: HexColor(red: 0, green: 0, blue: 0), classicOpacity: opacity,
            glassTint: nil, labels: true)
        return ConfigDocument(appearance: appearance, groups: [group("coding", "Coding")])
    }

    /// A keystroke button with the given id.
    static func button(_ id: String) -> BarItem {
        BarItem(id: id, kind: .button(.keystroke(keyCode: 53, modifiers: [])))
    }

    /// Input: no groups. Expected: refused with "found 0". Why: a file holds at least one group.
    @Test("no groups is refused")
    func zeroGroupsIsRefused() {
        #expect(Self.refusal(ConfigDocument(groups: [])) == "a config needs 1 to 16 groups, found 0")
    }

    /// Input: seventeen groups with unique ids and names. Expected: refused with "found 17". Why: a file holds at
    /// most sixteen groups.
    @Test("seventeen groups is refused")
    func seventeenGroupsIsRefused() {
        let groups = (1...17).map { Self.group("group-\($0)", "Group \($0)") }
        #expect(Self.refusal(ConfigDocument(groups: groups)) == "a config needs 1 to 16 groups, found 17")
    }

    /// Input: two groups that both have the id `coding`. Expected: refused with "two groups have the id 'coding'".
    /// Why: a group id names exactly one group.
    @Test("two groups with the same id are refused")
    func duplicateGroupIDIsRefused() {
        let groups = [Self.group("coding", "Coding"), Self.group("coding", "Work")]
        #expect(Self.refusal(ConfigDocument(groups: groups)) == "two groups have the id 'coding'")
    }

    /// Input: groups named `Coding` and `coding`, with different ids. Expected: refused with "two groups are named
    /// 'coding'". Why: names are unique ignoring case.
    @Test("two names that differ only in case are refused")
    func namesThatDifferOnlyInCaseAreRefused() {
        let groups = [Self.group("coding", "Coding"), Self.group("work", "coding")]
        #expect(Self.refusal(ConfigDocument(groups: groups)) == "two groups are named 'coding'")
    }

    /// Input: groups named `Coding ` with a trailing space, and `Coding`. Expected: refused with "two groups are named
    /// 'Coding'". Why: names are compared after trimming, as the reader compares them.
    @Test("two names that differ only by spaces are refused")
    func namesThatDifferOnlyBySpacesAreRefused() {
        let groups = [Self.group("coding", "Coding "), Self.group("work", "Coding")]
        #expect(Self.refusal(ConfigDocument(groups: groups)) == "two groups are named 'Coding'")
    }

    /// Input: a group named the empty text, and one named three spaces. Expected: each refused with "a group name must
    /// be 1 to 24 characters". Why: the length is counted after trimming, so spaces alone are an empty name.
    @Test("a name that is empty after trimming is refused")
    func blankNameIsRefused() {
        for name in ["", "   "] {
            let reason = Self.refusal(ConfigDocument(groups: [Self.group("coding", name)]))
            #expect(reason == "a group name must be 1 to 24 characters", "name '\(name)'")
        }
    }

    /// Input: a group named 25 `a` characters. Expected: refused with "a group name must be 1 to 24 characters".
    /// Why: 25 is over the limit.
    @Test("a name of 25 characters is refused")
    func nameOf25CharactersIsRefused() {
        let long = String(repeating: "a", count: 25)
        let reason = Self.refusal(ConfigDocument(groups: [Self.group("coding", long)]))
        #expect(reason == "a group name must be 1 to 24 characters")
    }

    /// Input: a classic opacity of 0.1, and one of 1.01. Expected: each refused, with the value in the reason. Why: the
    /// classic opacity is from 0.3 to 1, inclusive.
    @Test("a classic opacity outside 0.3 to 1 is refused")
    func opacityOutsideTheRangeIsRefused() {
        let low = Self.refusal(Self.document(opacity: 0.1))
        let high = Self.refusal(Self.document(opacity: 1.01))
        #expect(low == "classic opacity must be from 0.3 to 1.0, got 0.1")
        #expect(high == "classic opacity must be from 0.3 to 1.0, got 1.01")
    }

    /// Input: one group holding two buttons with the id `x`. Expected: refused with "group 'coding' has two items with
    /// the id 'x'". Why: item ids are unique within a group.
    @Test("two items with the same id in one group are refused")
    func duplicateItemIDIsRefused() {
        let reason = Self.refusal(Self.document(items: [Self.button("x"), Self.button("x")]))
        #expect(reason == "group 'coding' has two items with the id 'x'")
    }

    /// Input: one group holding a button with the id `jump` and a switchGroup button with the same id. Expected:
    /// refused with "group 'coding' has two items with the id 'jump'". Why: a switchGroup button shares the id space of
    /// its group, as any other item does.
    @Test("a switchGroup button and a button in one group may not share an id")
    func switchGroupAndButtonSharingAnIDIsRefused() {
        let jump = BarItem(id: "jump", kind: .button(.switchGroup(ConfigFixtures.mediaKeys)))
        let reason = Self.refusal(Self.document(items: [Self.button("jump"), jump]))
        #expect(reason == "group 'coding' has two items with the id 'jump'")
    }

    /// Input: a document with no groups. Expected: `encoded()` throws a ConfigRuleError with the reader's reason, and
    /// no other error type. Why: a caller tells a rule refusal from an encoder failure by this type.
    @Test("a refused document throws the typed ConfigRuleError with the reason")
    func refusalIsTheTypedRuleError() throws {
        do {
            _ = try ConfigDocument(groups: []).encoded()
            Issue.record("encoded() wrote a document with no groups")
        } catch let error as ConfigRuleError {
            #expect(error.message == "a config needs 1 to 16 groups, found 0")
        }
    }
}
