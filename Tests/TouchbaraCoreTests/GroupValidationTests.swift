import Testing

@testable import TouchbaraCore

@Suite("Groups in the version 2 file")
struct GroupValidationTests {
    /// Input: `function-keys`, `coding`, `coding-2`, `a` and `1`. Expected: each is a group id. Why: an id is made
    /// from the name in lowercase words joined by hyphens, with -2 added when the id is taken.
    @Test("group ids are lowercase words joined by single hyphens")
    func groupIDsAcceptTheMadeForm() {
        for raw in ["function-keys", "coding", "coding-2", "a", "1"] {
            #expect(GroupID(raw) != nil, "\(raw)")
        }
    }

    /// Input: `Coding`, `coding tools`, `coding_tools`, `coding.2` and `ünïcode`, then the empty text, `-coding`,
    /// `coding-` and `coding--tools`. Expected: none is a group id. Why: an id that no name can produce is refused,
    /// and a switchGroup target has the same syntax.
    @Test("text outside the id syntax is not a group id")
    func groupIDsRejectOtherText() {
        let spaced = ["Coding", "coding tools", "coding_tools", "coding.2", "ünïcode"]
        let edges = ["", "-coding", "coding-", "coding--tools"]
        for raw in spaced + edges {
            #expect(GroupID(raw) == nil, "\(raw)")
        }
    }

    /// Input: one group named Coding. Expected: a usable file with one group.
    /// Why: a file holds 1 to 16 groups.
    @Test("one group is valid")
    func oneGroupIsValid() {
        let result = ConfigFixtures.readGroups(ConfigFixtures.group())
        #expect(ConfigFixtures.document(result)?.groups.count == 1)
    }

    /// Input: eight groups with unique ids and names. Expected: a usable file with eight groups. Why: eight is one of
    /// the counts a file may hold, inside the sixteen the limit allows.
    @Test("eight groups is valid")
    func eightGroupsAreValid() {
        let groups = (1...8).map { ConfigFixtures.group(id: "group-\($0)", name: "Group \($0)") }
        let result = ConfigFixtures.readGroups(groups.joined(separator: ","))
        #expect(ConfigFixtures.document(result)?.groups.count == 8)
    }

    /// Input: `"groups":[]`. Expected: unusable. Why: a file needs at least one usable group.
    @Test("no groups is unusable")
    func zeroGroupsIsUnusable() {
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups("")))
    }

    /// Input: seventeen groups with unique ids and names. Expected: unusable.
    /// Why: the limit is sixteen groups.
    @Test("seventeen groups is unusable")
    func seventeenGroupsIsUnusable() {
        let groups = (1...17).map { ConfigFixtures.group(id: "group-\($0)", name: "Group \($0)") }
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups(groups.joined(separator: ","))))
    }

    /// Input: two groups that both have the id `coding`. Expected: unusable.
    /// Why: a group id names exactly one group.
    @Test("two groups with the same id are unusable")
    func duplicateGroupIDsAreUnusable() {
        let first = ConfigFixtures.group(id: "coding", name: "Coding")
        let second = ConfigFixtures.group(id: "coding", name: "Work")
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups(first + "," + second)))
    }

    /// Input: a group whose id is `Coding`. Expected: unusable. Why: a file id must follow the id syntax,
    /// so a hand-edited id is refused rather than repaired.
    @Test("a group id outside the id syntax is unusable")
    func badGroupIDSyntaxIsUnusable() {
        let result = ConfigFixtures.readGroups(ConfigFixtures.group(id: "Coding"))
        #expect(ConfigFixtures.isUnusable(result))
    }

    /// Input: a group named `A` (one character) and a group named 24 `a` characters. Expected: both usable, with the
    /// names kept. Why: a name is 1 to 24 characters.
    @Test("names of one character and of 24 characters are valid")
    func nameLengthsAtTheLimitsAreValid() {
        let full = String(repeating: "a", count: 24)
        let one = ConfigFixtures.document(ConfigFixtures.readGroups(ConfigFixtures.group(name: "A")))
        let long = ConfigFixtures.document(ConfigFixtures.readGroups(ConfigFixtures.group(name: full)))
        #expect(one?.groups.first?.name == "A")
        #expect(long?.groups.first?.name == full)
    }

    /// Input: a group named 25 `a` characters, and a group with the empty name. Expected: both unusable. Why: 25 is
    /// over the limit and an empty name is under it.
    @Test("a name of 25 characters, or an empty name, is unusable")
    func nameOutsideTheLimitsIsUnusable() {
        let tooLong = String(repeating: "a", count: 25)
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups(ConfigFixtures.group(name: tooLong))))
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups(ConfigFixtures.group(name: ""))))
    }

    /// Input: a group named three spaces. Expected: unusable. Why: the length is measured after trimming, so spaces
    /// alone are an empty name.
    @Test("a name that is only spaces is empty after trimming, so unusable")
    func blankNameIsUnusable() {
        let result = ConfigFixtures.readGroups(ConfigFixtures.group(name: "   "))
        #expect(ConfigFixtures.isUnusable(result))
    }

    /// Input: the name `  Coding  `, and 24 `a` characters with two spaces on each side. Expected: the names are kept
    /// trimmed, as `Coding` and the 24 characters. Why: the length is measured after trimming, and the trimmed name
    /// is the one the file keeps.
    @Test("a name is trimmed before it is checked and kept trimmed")
    func namesAreTrimmedAndKept() {
        let padded = "  " + String(repeating: "a", count: 24) + "  "
        let coding = ConfigFixtures.document(
            ConfigFixtures.readGroups(ConfigFixtures.group(name: "  Coding  ")))
        let long = ConfigFixtures.document(ConfigFixtures.readGroups(ConfigFixtures.group(name: padded)))
        #expect(coding?.groups.first?.name == "Coding")
        #expect(long?.groups.first?.name == String(repeating: "a", count: 24))
    }

    /// Input: groups named `Coding` and `coding`; groups named `Ärger` and `ärger`; and `Coding` with `Coding Tools`.
    /// Expected: the first two are unusable and the third is usable. Why: names are unique ignoring case, and two
    /// names that share a word are different names.
    @Test("names are unique ignoring case")
    func namesAreUniqueIgnoringCase() {
        let plain = ConfigFixtures.group(id: "coding", name: "Coding") + ","
        let lower = ConfigFixtures.group(id: "work", name: "coding")
        let umlaut = ConfigFixtures.group(id: "a-one", name: "Ärger") + ","
        let umlautLower = ConfigFixtures.group(id: "a-two", name: "ärger")
        let tools = ConfigFixtures.group(id: "coding-tools", name: "Coding Tools")
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups(plain + lower)))
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups(umlaut + umlautLower)))
        #expect(ConfigFixtures.document(ConfigFixtures.readGroups(plain + tools)) != nil)
    }

    /// Input: a name of 24 Japanese characters, then one of 25. Expected: 24 is usable and 25 is unusable. Why: a
    /// name may be in any script, and the limit counts characters rather than bytes.
    @Test("names in any script are counted in characters")
    func namesOfAnyScriptAreCountedInCharacters() {
        let full = String(repeating: "作", count: 24)
        let over = String(repeating: "作", count: 25)
        #expect(ConfigFixtures.document(ConfigFixtures.readGroups(ConfigFixtures.group(name: full))) != nil)
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.readGroups(ConfigFixtures.group(name: over))))
    }

    /// Input: one group holding two items that both have the id `esc`. Expected: unusable. Why: item ids are unique
    /// within a group.
    @Test("two items with the same id in one group are unusable")
    func duplicateItemIDInOneGroupIsUnusable() {
        let esc = #"{"type":"button","id":"esc","action":{"type":"keystroke","keyCode":53}}"#
        let result = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(esc),\(esc)]"))
        #expect(ConfigFixtures.isUnusable(result))
    }

    /// Input: one group holding a button with the id `jump` and a switchGroup button with the same id. Expected:
    /// unusable. Why: a switchGroup button is an item like any other, so it shares the id rule of its group.
    @Test("a switchGroup button and a button in one group may not share an id")
    func switchGroupAndButtonSharingAnIDIsUnusable() {
        let button = #"{"type":"button","id":"jump","action":{"type":"keystroke","keyCode":53}}"#
        let jump = #"{"type":"button","id":"jump","action":{"type":"switchGroup","group":"work"}}"#
        let result = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(button),\(jump)]"))
        #expect(ConfigFixtures.isUnusable(result))
    }

    /// Input: two groups that each hold an item with the id `esc`. Expected: usable. Why: item ids need to be unique
    /// only within a group, so one id may appear in two groups, as version 1 allowed across layers.
    @Test("the same item id in two different groups is accepted")
    func sameItemIDInTwoGroupsIsAccepted() {
        let esc = #"{"type":"button","id":"esc","action":{"type":"keystroke","keyCode":53}}"#
        let first = ConfigFixtures.group(id: "coding", name: "Coding", items: "[\(esc)]")
        let second = ConfigFixtures.group(id: "work", name: "Work", items: "[\(esc)]")
        #expect(ConfigFixtures.document(ConfigFixtures.readGroups(first + "," + second)) != nil)
    }

    /// Input: `unused` holds two items that both have the id `gap`. Expected: usable. Why: the unused list may repeat
    /// ids, as it does in version 1.
    @Test("unused may hold two items with the same id")
    func unusedMayRepeatItemIDs() {
        let gap = #"{"type":"spacer","id":"gap"}"#
        let json = #"{"version":2,"unused":[\#(gap),\#(gap)]}"#
        #expect(ConfigFixtures.document(ConfigFixtures.parse(json)) != nil)
    }

    /// Input: a group with an empty item list. Expected: usable, with no items. Why: an empty group is valid, so a
    /// user can empty a group and fill it later.
    @Test("an empty group is valid")
    func anEmptyGroupIsValid() {
        let result = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[]"))
        #expect(ConfigFixtures.document(result)?.groups.first?.items.isEmpty == true)
    }

    /// Input: group `function-keys` with a switchGroup button whose target is `function-keys`. Expected: usable. Why:
    /// a button that names its own group is valid, and it does nothing when pressed.
    @Test("a switchGroup button that names its own group is valid")
    func switchToItsOwnGroupIsValid() {
        let own = #"{"type":"button","id":"here","action":{"type":"switchGroup","group":"function-keys"}}"#
        let group = ConfigFixtures.group(id: "function-keys", name: "Function Keys", items: "[\(own)]")
        #expect(ConfigFixtures.document(ConfigFixtures.readGroups(group)) != nil)
    }

    /// Input: a switchGroup button whose target is `gone`, which is not a group in the file. Expected: usable. Why:
    /// a missing target loads and is drawn disabled with a notice, so one hand edit does not make the whole file
    /// unusable.
    @Test("a switchGroup to a missing group is valid and is drawn disabled later")
    func switchToAMissingGroupIsValid() {
        let jump = #"{"type":"button","id":"gone","action":{"type":"switchGroup","group":"gone"}}"#
        let group = ConfigFixtures.group(items: "[\(jump)]")
        #expect(ConfigFixtures.document(ConfigFixtures.readGroups(group)) != nil)
    }

    /// Input: switchGroup buttons whose targets are `Coding Tools` and the empty text. Expected: unusable for both.
    /// Why: a target has the same syntax as a group id.
    @Test("a switchGroup target outside the id syntax is unusable")
    func switchTargetOutsideTheSyntaxIsUnusable() {
        for target in ["Coding Tools", ""] {
            let jump = #"{"type":"button","id":"jump","action":{"type":"switchGroup","group":"\#(target)"}}"#
            let result = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(jump)]"))
            #expect(ConfigFixtures.isUnusable(result), "\(target)")
        }
    }

    /// Input: a group with no `items` key. Expected: usable, with an empty item list. Why: a missing field
    /// takes its default, and the default item list is empty.
    @Test("a group without items is an empty group")
    func groupWithoutItemsIsEmpty() {
        let json = #"{"version":2,"groups":[{"id":"coding","name":"Coding"}]}"#
        #expect(ConfigFixtures.document(ConfigFixtures.parse(json))?.groups.first?.items.isEmpty == true)
    }

    /// Input: a group with no `name` key. Expected: unusable. Why: a name has no default, so a group without one is
    /// refused.
    @Test("a group without a name is unusable")
    func groupWithoutNameIsUnusable() {
        let json = #"{"version":2,"groups":[{"id":"coding","items":[]}]}"#
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.parse(json)))
    }

    /// Input: a group with no `symbol` key. Expected: the icon for a new group, `square.grid.2x2`. Why: a missing
    /// field takes its default, and a new group starts with that icon.
    @Test("a group without a symbol gets the new group icon")
    func groupWithoutSymbolGetsTheNewGroupIcon() {
        let json = #"{"version":2,"groups":[{"id":"coding","name":"Coding","items":[]}]}"#
        #expect(
            ConfigFixtures.document(ConfigFixtures.parse(json))?.groups.first?.symbol == "square.grid.2x2")
    }
}

/// The reader's plain reasons for the group rules, and the files the reader accepts. The writer's reasons are in
/// ConfigDocumentRefusalTests, and one list of rules checks both.
@Suite("Group rules: the reader's plain reasons, and the files it accepts")
struct GroupValidationReasonTests {
    static let switchModeReason = "a button uses switchMode, which version 2 replaces with switchGroup"

    /// The plain reason of an unusable file, or nil for any other result.
    static func reason(_ result: ConfigParseResult) -> String? {
        guard case .unusable(let message) = result else { return nil }
        return message
    }

    /// A document with two groups, named One and Two, that both have the id `id`.
    static func twoGroups(sharing id: String) -> ConfigDocument {
        let first = ConfigDocumentRefusalTests.group(id, "One")
        let second = ConfigDocumentRefusalTests.group(id, "Two")
        return ConfigDocument(groups: [first, second])
    }

    /// Input: one broken file for each of eight rules: seventeen groups; two groups with one id; names that differ
    /// only in case; a name of 25 characters; a classic opacity of 0.1; two items with one id in a group; a switchMode
    /// button in a group; and one in unused. Expected: each file is unusable with the plain reason of its rule. Why:
    /// the reader keeps the reasons the rules have always given, so the user reads the same words for each rule.
    @Test("each rule gives the reader's plain reason")
    func readerGivesEachRuleItsReason() {
        let esc = #"{"type":"button","id":"esc","action":{"type":"keystroke","keyCode":53}}"#
        let mode = #"{"type":"button","id":"mode","action":{"type":"switchMode","mode":"controls"}}"#
        let coding = ConfigFixtures.group(id: "coding", name: "Coding")
        let work = ConfigFixtures.group(id: "coding", name: "Work")
        let renamed = ConfigFixtures.group(id: "work", name: "coding")
        let seventeen = (1...17).map { ConfigFixtures.group(id: "group-\($0)", name: "Group \($0)") }
        let seventeenFile = ConfigFixtures.readGroups(seventeen.joined(separator: ","))
        #expect(Self.reason(seventeenFile) == "a config needs 1 to 16 groups, found 17")
        let sameIDFile = ConfigFixtures.readGroups(coding + "," + work)
        #expect(Self.reason(sameIDFile) == "two groups have the id 'coding'")
        let sameNameFile = ConfigFixtures.readGroups(coding + "," + renamed)
        #expect(Self.reason(sameNameFile) == "two groups are named 'coding'")
        let long = ConfigFixtures.group(name: String(repeating: "a", count: 25))
        #expect(Self.reason(ConfigFixtures.readGroups(long)) == "a group name must be 1 to 24 characters")
        // An opacity of 0.1 is a bad scalar: it loads at 1 with a warning, so it is no longer a reason.
        let opacity = #"{"version":2,"appearance":{"classic":{"opacity":0.1}}}"#
        #expect(ConfigFixtures.document(ConfigFixtures.parse(opacity))?.appearance.classicOpacity == 1)
        let escTwice = ConfigFixtures.group(items: "[\(esc),\(esc)]")
        #expect(
            Self.reason(ConfigFixtures.readGroups(escTwice))
                == "group 'coding' has two items with the id 'esc'")
        let modeInGroup = ConfigFixtures.group(items: "[\(mode)]")
        #expect(Self.reason(ConfigFixtures.readGroups(modeInGroup)) == Self.switchModeReason)
        let modeInUnused = #"{"version":2,"unused":[\#(mode)]}"#
        #expect(Self.reason(ConfigFixtures.parse(modeInUnused)) == Self.switchModeReason)
    }

    /// Input: eleven files the reader accepts, each at an edge of a rule: the defaults; eight groups; a name of 24
    /// characters padded with spaces; a name of one character; an empty group; a switchGroup button to a group that is
    /// not in the file; a switchGroup button with a width; a repeated id in unused; one item id in two groups; and
    /// classic opacities of 0.3 and 1. Expected: each reads as a document, is written without a refusal, and reads back
    /// equal. Why: a file this app saves is one the reader reads, so a save cannot lock the bar.
    @Test("every document the reader accepts also encodes, and reads back equal")
    func everyAcceptedDocumentEncodes() throws {
        let eight = (1...8).map { ConfigFixtures.group(id: "group-\($0)", name: "Group \($0)") }
        let padded = "  " + String(repeating: "a", count: 24) + "  "
        let missing = #"{"type":"button","id":"gone","action":{"type":"switchGroup","group":"gone"}}"#
        let width = #"{"type":"button","id":"wide","width":82,"action":{"type":"switchGroup","group":"a"}}"#
        let spacer = #"{"type":"spacer","id":"gap"}"#
        let esc = #"{"type":"button","id":"esc","action":{"type":"keystroke","keyCode":53}}"#
        let first = ConfigFixtures.group(id: "coding", items: "[\(esc)]")
        let second = ConfigFixtures.group(id: "work", name: "Work", items: "[\(esc)]")
        // One file per line; each line is read as its own file.
        let files = """
            {"version":2}
            {"version":2,"groups":[\(eight.joined(separator: ","))]}
            {"version":2,"groups":[\(ConfigFixtures.group(name: padded))]}
            {"version":2,"groups":[\(ConfigFixtures.group(name: "A"))]}
            {"version":2,"groups":[\(ConfigFixtures.group(items: "[]"))]}
            {"version":2,"groups":[\(ConfigFixtures.group(items: "[\(missing)]"))]}
            {"version":2,"groups":[\(ConfigFixtures.group(items: "[\(width)]"))]}
            {"version":2,"unused":[\(spacer),\(spacer)]}
            {"version":2,"groups":[\(first),\(second)]}
            {"version":2,"appearance":{"classic":{"opacity":0.3}}}
            {"version":2,"appearance":{"classic":{"opacity":1}}}
            """.split(separator: "\n").map(String.init)
        for json in files {
            let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)), "\(json)")
            #expect(ConfigDocumentRefusalTests.refusal(document) == nil, "\(json)")
            let data = try document.encoded()
            #expect(ConfigParser.parse(data) == .document(document), "\(json)")
        }
    }

    /// Input: two groups whose id is 41 `a` characters, one word. Expected: refused with the id cut to its first 40
    /// characters and "..." after them. Why: an echoed id is cut, so a long id cannot fill the message.
    @Test("an id of 41 characters is cut to 40 characters and three dots in the reason")
    func longIDIsCutInTheReason() {
        let id = String(repeating: "a", count: 41)
        let cut = String(repeating: "a", count: 40) + "..."
        let reason = ConfigDocumentRefusalTests.refusal(Self.twoGroups(sharing: id))
        #expect(reason == "two groups have the id '\(cut)'")
    }

    /// Input: two groups whose id is 40 `a` characters. Expected: refused with the whole id. Why: 40 characters is the
    /// limit, and an id of that length is not cut.
    @Test("an id of 40 characters is kept whole in the reason")
    func id40IsKeptWhole() {
        let id = String(repeating: "a", count: 40)
        let reason = ConfigDocumentRefusalTests.refusal(Self.twoGroups(sharing: id))
        #expect(reason == "two groups have the id '\(id)'")
    }
}
