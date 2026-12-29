import Foundation
import Testing

@testable import TouchbaraCore

/// Helpers shared by the four version 2 test files. They parse JSON text and read the outcome.
enum ConfigFixtures {
    static let functionKeys = GroupID("function-keys")!
    static let mediaKeys = GroupID("media-keys")!
    static let coding = GroupID("coding")!

    /// Parses `json` as the bytes of a config file.
    static func parse(_ json: String) -> ConfigParseResult {
        ConfigParser.parse(Data(json.utf8))
    }

    /// The document of a usable file, with or without warnings, or nil for an unusable file and for the old
    /// format.
    static func document(_ result: ConfigParseResult) -> ConfigDocument? {
        switch result {
        case .document(let document):
            return document
        case .warned(let parsed):
            return parsed.config
        case .oldFormat, .unusable:
            return nil
        }
    }

    /// The warnings a usable file raised, or no warnings for any other result.
    static func warnings(_ result: ConfigParseResult) -> [ConfigWarning] {
        guard case .warned(let parsed) = result else { return [] }
        return parsed.warnings
    }

    /// True for an unusable file, whatever its message says.
    static func isUnusable(_ result: ConfigParseResult) -> Bool {
        guard case .unusable = result else { return false }
        return true
    }

    /// The plain reason of an unusable file, or nil for any other result.
    static func reason(_ result: ConfigParseResult) -> String? {
        guard case .unusable(let message) = result else { return nil }
        return message
    }

    /// Parses a version 2 file whose `groups` array holds the JSON text `groups`. Empty text gives no groups.
    static func readGroups(_ groups: String) -> ConfigParseResult {
        parse(#"{"version":2,"groups":[\#(groups)]}"#)
    }

    /// One group object as JSON text. `items` is the JSON text of its item array.
    static func group(id: String = "coding", name: String = "Coding", items: String = "[]") -> String {
        #"{"id":"\#(id)","name":"\#(name)","items":\#(items)}"#
    }
}

@Suite("Config file reader (version 2)")
struct ConfigParserTests {
    /// Input: `{}`. Expected: unusable with the message "missing version". Why: a file with no version and no
    /// version 1 key is neither version 2 nor the old format, so it is never used and never set aside.
    @Test("an empty object is unusable with the message missing version")
    func emptyObjectIsMissingVersion() {
        #expect(ConfigFixtures.parse("{}") == .unusable(message: "missing version"))
    }

    /// Input: a group list with no version. Expected: unusable with "missing version". Why: a group list is a
    /// version 2 key, but without the version the file is not read as version 2, and it is not the old format
    /// either.
    @Test("a file with groups and no version is unusable, not read as version 2")
    func groupsWithoutVersionIsMissingVersion() {
        let json = #"{"groups":[{"id":"coding","name":"Coding","items":[]}]}"#
        #expect(ConfigFixtures.parse(json) == .unusable(message: "missing version"))
    }

    /// Input: the version 1 keys `barHeight`, `functionKeys` and `controls`, with no version. Expected: the old
    /// format. Why: the store sets this file aside as config.v1.json.bak, and never reads it as version 2.
    @Test("a version 1 file with no version is the old format")
    func version1FileIsOldFormat() {
        let json = #"{"barHeight":40,"functionKeys":[],"controls":[]}"#
        #expect(ConfigFixtures.parse(json) == .oldFormat)
    }

    /// Input: `{"functionKeys":"broken","controls":5}`, with no version. Expected: the old format. Why: the old
    /// format is found from its keys alone, so setting the file aside never needs its layers to parse.
    @Test("a version 1 file with broken layers is still the old format, found from its keys")
    func brokenVersion1LayersAreStillOldFormat() {
        #expect(ConfigFixtures.parse(#"{"functionKeys":"broken","controls":5}"#) == .oldFormat)
    }

    /// Input: `{"unused":[]}`, with no version. Expected: the old format. Why: `unused` is a version 1 key, so a
    /// file whose only version 1 key is `unused` is set aside rather than left alone.
    @Test("a file with no version whose only version 1 key is unused is the old format")
    func unusedAloneIsOldFormat() {
        #expect(ConfigFixtures.parse(#"{"unused":[]}"#) == .oldFormat)
    }

    /// Input: the version 2 sections `bar`, `appearance` and `integrations`, with no version and no version 1 key.
    /// Expected: missing version. Why: none of these keys is a version 1 key, so the file is not the old format.
    @Test("version 2 sections without a version are missing version, not the old format")
    func version2SectionsWithoutVersionAreMissingVersion() {
        let json = #"{"bar":{"height":40},"appearance":{},"integrations":{}}"#
        #expect(ConfigFixtures.parse(json) == .unusable(message: "missing version"))
    }

    /// Input: a whole version 2 document with its `version` deleted by hand. It still holds a `groups` list and
    /// `"unused": []`, which the writer always writes. Expected: unusable with the message "missing version", and the
    /// file is left alone. Why: a version 2 file written by us always has groups, so a file with a groups key is never
    /// the old format, even when it also has a version 1 key such as `unused`.
    @Test("a version 2 document with its version deleted is missing version, even while it still has unused")
    func versionDeletedFromDocumentWithGroupsIsMissingVersion() {
        let json = #"""
            {"bar":{"height":40},"groups":[{"id":"coding","name":"Coding","items":[]}],"unused":[]}
            """#
        #expect(ConfigFixtures.parse(json) == .unusable(message: "missing version"))
    }

    /// Input: `{"version":3,"groups":"not a list"}`. Expected: unusable with the newer message. Why: the version is
    /// read first, so a file from a newer Touchbara is reported as newer even when its content is one this app
    /// cannot read, and it is never overwritten.
    @Test("a higher version is unusable with the newer message, even when its content is unreadable")
    func higherVersionIsNewer() {
        let json = #"{"version":3,"groups":"not a list"}"#
        let newer = "This config file is from a newer Touchbara."
        #expect(ConfigFixtures.parse(json) == .unusable(message: newer))
    }

    /// Input: `{"version":1,"functionKeys":[],"controls":[]}`. Expected: unusable, not the old format. Why: the old
    /// format has no version at all, and an explicit version 1 is an unknown version, which is left alone.
    @Test("an explicit version 1 is an unknown version, not the old format")
    func explicitVersion1IsUnusable() {
        let json = #"{"version":1,"functionKeys":[],"controls":[]}"#
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.parse(json)))
    }

    /// Input: `{"version":"2"}` and `{"version":2.5}`. Expected: unusable for both. Why: the version is the whole
    /// number 2, so neither a text nor a fraction is a version this app reads.
    @Test("a version that is not the whole number 2 is unusable")
    func versionMustBeTheWholeNumberTwo() {
        for json in [#"{"version":"2"}"#, #"{"version":2.5}"#] {
            #expect(ConfigFixtures.isUnusable(ConfigFixtures.parse(json)), "\(json)")
        }
    }

    /// Input: `{"version":2}`. Expected: the defaults. Why: every section that is missing takes its default.
    @Test("a version 2 file with only the version decodes to the defaults")
    func versionOnlyIsTheDefaults() {
        #expect(ConfigFixtures.parse(#"{"version":2}"#) == .document(ConfigDocument.defaults))
    }

    /// Input: `{"version":2,"bar":{}}`. Expected: a 40 point bar. Why: a missing field takes its default.
    @Test("a bar section without a height takes the 40 point default")
    func missingHeightIsTheDefault() throws {
        let json = #"{"version":2,"bar":{}}"#
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
        #expect(document.barHeight == 40)
    }

    /// Input: `{"version":2,"appearance":{}}`. Expected: the default appearance. Why: each appearance field that is
    /// missing takes its default.
    @Test("an empty appearance section takes the default appearance")
    func missingAppearanceIsTheDefault() throws {
        let json = #"{"version":2,"appearance":{}}"#
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
        #expect(document.appearance == Appearance.defaults)
    }

    /// Input: `{"version":2}`, which has no `groups` key. Expected: the two prebuilt groups, `function-keys` and
    /// `media-keys`. Why: a missing groups section takes the prebuilt groups, so a file without one shows the bar
    /// as it is today.
    @Test("a version 2 file without groups gets the two prebuilt groups")
    func missingGroupsAreThePrebuiltGroups() throws {
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(#"{"version":2}"#)))
        #expect(document.groups.map(\.id) == [ConfigFixtures.functionKeys, ConfigFixtures.mediaKeys])
    }

    /// Input: bar heights 100 and 10 points, outside 30 to 60. Expected: each file loads at the 40 point
    /// default, with one warning. Why: an out of range height is a bad scalar, so it warns and takes its
    /// default. The clamp stays for values set in code (ConfigDocument.clampBarHeight).
    @Test("a bar height outside 30 to 60 points warns and the bar uses 40 points")
    func heightOutsideTheRangeWarnsAndUsesTheDefault() throws {
        let tall = #"{"version":2,"bar":{"height":100}}"#
        let short = #"{"version":2,"bar":{"height":10}}"#
        let high = try #require(ConfigFixtures.document(ConfigFixtures.parse(tall)))
        let low = try #require(ConfigFixtures.document(ConfigFixtures.parse(short)))
        #expect(high.barHeight == 40)
        #expect(low.barHeight == 40)
        #expect(ConfigFixtures.warnings(ConfigFixtures.parse(tall)).count == 1)
        #expect(ConfigFixtures.warnings(ConfigFixtures.parse(short)).count == 1)
    }

    /// Input: `{"version":2,"bar":{"height":"tall"}}`. Expected: the file loads at 40 points, with one
    /// warning that names the height and the value. Why: a value that is not a number is a bad scalar. It
    /// warns and takes its default, and the rest of the file still loads.
    @Test("a height that is not a number warns and the file loads at 40 points")
    func heightThatIsNotANumberWarns() {
        let json = #"{"version":2,"bar":{"height":"tall"}}"#
        #expect(ConfigFixtures.document(ConfigFixtures.parse(json))?.barHeight == 40)
        #expect(ConfigFixtures.warnings(ConfigFixtures.parse(json)).count == 1)
    }

    /// Input: a glass style with tint #FF8800, a classic colour #1E90FF at opacity 0.5, and labels off. Expected:
    /// every field is read as written. Why: both style branches are kept, so a save never drops the one that is not
    /// in use.
    @Test("every appearance field is read as written, including both style branches")
    func appearanceFieldsAreReadAsWritten() throws {
        let json = ##"""
            {"version":2,"appearance":{"style":"glass","labels":false,
             "classic":{"color":"#1E90FF","opacity":0.5},"glass":{"tint":"#FF8800"}}}
            """##
        let appearance = try #require(ConfigFixtures.document(ConfigFixtures.parse(json))?.appearance)
        #expect(appearance.style == .glass)
        #expect(appearance.classicColor == HexColor(red: 30, green: 144, blue: 255))
        #expect(appearance.classicOpacity == 0.5)
        #expect(appearance.glassTint == HexColor(red: 255, green: 136, blue: 0))
        #expect(appearance.labels == false)
    }

    /// Input: a glass tint of `null`, and a glass object with no tint key. Expected: no tint in both cases. Why:
    /// null and a missing key both mean no tint.
    @Test("a tint of null and a missing tint both mean no tint")
    func nullAndMissingTintMeanNoTint() throws {
        let nullTint = ##"{"version":2,"appearance":{"glass":{"tint":null}}}"##
        let noTintKey = #"{"version":2,"appearance":{"glass":{}}}"#
        for json in [nullTint, noTintKey] {
            let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
            #expect(document.appearance.glassTint == nil, "\(json)")
        }
    }

    /// Input: classic opacity 0.3 and 1, then 0.29 and 1.01. Expected: 0.3 and 1 load with no warning, and
    /// 0.29 and 1.01 load at opacity 1 with one warning each. Why: the range is 0.3 to 1 and is inclusive at
    /// both ends. An opacity outside it is a bad scalar, so it takes the default.
    @Test("classic opacity from 0.3 to 1 is inclusive; values outside it warn and use 1")
    func opacityBoundsAreInclusive() {
        for opacity in ["0.3", "1"] {
            let json = #"{"version":2,"appearance":{"classic":{"opacity":\#(opacity)}}}"#
            #expect(ConfigFixtures.document(ConfigFixtures.parse(json)) != nil, "opacity \(opacity)")
            #expect(ConfigFixtures.warnings(ConfigFixtures.parse(json)).isEmpty, "opacity \(opacity)")
        }
        for opacity in ["0.29", "1.01"] {
            let json = #"{"version":2,"appearance":{"classic":{"opacity":\#(opacity)}}}"#
            #expect(ConfigFixtures.document(ConfigFixtures.parse(json))?.appearance.classicOpacity == 1)
            #expect(ConfigFixtures.warnings(ConfigFixtures.parse(json)).count == 1, "opacity \(opacity)")
        }
    }

    /// Input: style `dark`; colours `1E90FF` (no #), `#12345` and `#GGGGGG`; glass tint `orange`; labels
    /// `yes`. Expected: each loads with one warning. Why: a bad appearance value is a bad scalar, so it warns
    /// and takes its default, and it never replaces the whole file silently.
    @Test("a bad appearance value warns and takes its default")
    func badAppearanceValuesWarn() {
        let style = #"{"version":2,"appearance":{"style":"dark"}}"#
        let noHash = ##"{"version":2,"appearance":{"classic":{"color":"1E90FF"}}}"##
        let shortHex = ##"{"version":2,"appearance":{"classic":{"color":"#12345"}}}"##
        let badDigit = ##"{"version":2,"appearance":{"classic":{"color":"#GGGGGG"}}}"##
        let tint = ##"{"version":2,"appearance":{"glass":{"tint":"orange"}}}"##
        let labels = #"{"version":2,"appearance":{"labels":"yes"}}"#
        for json in [style, noHash, shortHex, badDigit, tint, labels] {
            #expect(ConfigFixtures.warnings(ConfigFixtures.parse(json)).count == 1, "\(json)")
        }
    }

    /// Input: `{"version":2,"integrations":[]}`. Expected: the file loads with an empty integrations section
    /// and one warning. Why: integrations is reserved as an object, and a wrong type is a bad value that
    /// takes its default, which is an empty object.
    @Test("integrations that is not an object warns and the file loads with an empty section")
    func integrationsThatIsNotAnObjectWarns() {
        let json = #"{"version":2,"integrations":[]}"#
        #expect(ConfigFixtures.document(ConfigFixtures.parse(json))?.integrations.isEmpty == true)
        #expect(ConfigFixtures.warnings(ConfigFixtures.parse(json)).count == 1)
    }

    /// Input: a group button whose action is `switchMode`, and the same button in `unused`. Expected: unusable both
    /// times. Why: version 2 replaces the mode switch with `switchGroup`, so a version 2 file that still has one is
    /// refused.
    @Test("a switchMode action is unusable in a version 2 file, in a group or in unused")
    func switchModeIsUnusable() {
        let mode = #"{"type":"button","id":"mode","action":{"type":"switchMode","mode":"controls"}}"#
        let inGroup = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(mode)]"))
        #expect(ConfigFixtures.isUnusable(inGroup))
        let inUnused = #"{"version":2,"unused":[\#(mode)]}"#
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.parse(inUnused)))
    }

    /// Input: a button whose action type is `teleport`. Expected: unusable. Why: an action this app does not know is
    /// refused and never guessed at.
    @Test("an unknown action type is unusable")
    func unknownActionIsUnusable() {
        let item = #"{"type":"button","id":"jump","action":{"type":"teleport"}}"#
        #expect(
            ConfigFixtures.isUnusable(ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(item)]"))))
    }

    /// Input: a button with the action `{"type":"switchGroup","group":"media-keys"}`. Expected: an item that switches
    /// to media-keys. Why: this is the version 2 way for a button to jump to one group.
    @Test("a switchGroup button decodes to the group it names")
    func switchGroupDecodesToItsTarget() throws {
        let item = #"""
            {"type":"button","id":"to-media","title":"Media",
             "action":{"type":"switchGroup","group":"media-keys"}}
            """#
        let result = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(item)]"))
        let document = try #require(ConfigFixtures.document(result))
        let group = try #require(document.groups.first)
        let expected = BarItem(
            id: "to-media", kind: .button(.switchGroup(ConfigFixtures.mediaKeys)), title: "Media")
        #expect(group.items == [expected])
    }

    /// Input: a button that opens `file:///tmp/run.command`. Expected: unusable. Why: the rule that `openURL` never
    /// opens a script still holds in version 2, which is a security rule.
    @Test("openURL to a script is still refused in a version 2 file")
    func openURLToScriptIsUnusable() {
        let item = #"""
            {"type":"button","id":"run",
             "action":{"type":"openURL","url":"file:///tmp/run.command"}}
            """#
        #expect(
            ConfigFixtures.isUnusable(ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(item)]"))))
    }

    /// Input: an item of type `gizmo`. Expected: unusable. Why: an item kind this app does not know is refused, as
    /// it is in version 1.
    @Test("an unknown item type is unusable")
    func unknownItemTypeIsUnusable() {
        let item = #"{"type":"gizmo","id":"x"}"#
        #expect(
            ConfigFixtures.isUnusable(ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(item)]"))))
    }

    /// Input: a toggle that names the level setting `outputVolume`. Expected: unusable. Why: the version 1 item rule
    /// (a toggle needs a flag setting) carries over to the items of version 2.
    @Test("a toggle that names a level setting is unusable, as in version 1")
    func toggleWithLevelSettingIsUnusable() {
        let item = #"{"type":"toggle","id":"vol","setting":"outputVolume"}"#
        #expect(
            ConfigFixtures.isUnusable(ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(item)]"))))
    }

    /// Input: the text `not json`. Expected: unusable. Why: a file that is not JSON is never used and never
    /// overwritten.
    @Test("text that is not JSON is unusable")
    func notJSONIsUnusable() {
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.parse("not json")))
    }

    /// Input: the array `[]`, and `{"version":2,"bar":40}` where a section must be an object. Expected: unusable for
    /// both. Why: the file is one JSON object and each section is an object, so the shape is checked first.
    @Test("a top level array, or a section that is not an object, is unusable")
    func wrongShapeIsUnusable() {
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.parse("[]")))
        #expect(ConfigFixtures.isUnusable(ConfigFixtures.parse(#"{"version":2,"bar":40}"#)))
    }
}

/// The width of a switchGroup button, the bounded reason for a long bad value, and the plain reason for an unknown
/// version.
@Suite("Config file reader: widths, bounded reasons and the unknown version (version 2)")
struct ConfigParserDetailTests {
    /// Input: a switchGroup button with the width 82, and one with a flexible width of minimum 120 and preferred 240.
    /// Expected: the widths are read as `.fixed(82)` and `.flexible(minimum: 120, preferred: 240)`. Why: a width set on
    /// a switchGroup button is read, so a save does not reset it to Auto.
    @Test("a switchGroup button's width is read, fixed or flexible")
    func switchGroupWidthIsRead() throws {
        let fixed = #"{"type":"button","id":"s","width":82,"action":{"type":"switchGroup","group":"a"}}"#
        let flexible = #"""
            {"type":"button","id":"f","width":{"minimum":120,"preferred":240},
             "action":{"type":"switchGroup","group":"a"}}
            """#
        let result = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(fixed),\(flexible)]"))
        let group = try #require(ConfigFixtures.document(result)?.groups.first)
        let target = GroupID("a")!
        let fixedItem = BarItem(id: "s", kind: .button(.switchGroup(target)), width: .fixed(82))
        let flexibleItem = BarItem(
            id: "f", kind: .button(.switchGroup(target)), width: .flexible(minimum: 120, preferred: 240))
        #expect(group.items == [fixedItem, flexibleItem])
    }

    /// Input: an appearance style of 10,000 `x` characters. Expected: the file loads with one warning whose
    /// text has the first 40 characters of the value, then "...", and is under 150 characters. Why: an echoed
    /// value is cut, so a hand-edited file cannot fill the menu or the notice with its text.
    @Test("a 10,000-character bad style gives a warning of bounded length")
    func longBadStyleGivesABoundedWarning() {
        let long = String(repeating: "x", count: 10_000)
        let result = ConfigFixtures.parse(#"{"version":2,"appearance":{"style":"\#(long)"}}"#)
        let cut = String(repeating: "x", count: 40)
        let messages = ConfigFixtures.warnings(result).map(\.message)
        let expected = "appearance.style '\(cut)...' is not classic or glass. This run uses classic."
        #expect(messages == [expected])
        #expect((messages.first?.count ?? 0) < 150)
    }

    /// Input: the versions 0, -1, 1, null, "2" and 2.5. Expected: each is unusable with the reason "This config file
    /// has a version Touchbara does not read.". Why: a version that is neither 2 nor higher is not called newer, which
    /// would be false.
    @Test("a version that is neither 2 nor higher is unusable with the plain unknown-version reason")
    func unknownVersionGivesThePlainReason() {
        let reason = "This config file has a version Touchbara does not read."
        for version in ["0", "-1", "1", "null", #""2""#, "2.5"] {
            let result = ConfigFixtures.parse(#"{"version":\#(version)}"#)
            #expect(result == .unusable(message: reason), "version \(version)")
        }
    }
}
