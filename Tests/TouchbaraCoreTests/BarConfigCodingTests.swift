import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// The version 2 reader and writer for the bar section, the groups and their items. The file keeps its old name.
@Suite("Bar config JSON")
struct BarConfigCodingTests {
    @Test("the defaults use a 40 point bar and the default layouts")
    func defaults() {
        // Input: ConfigDocument.defaults. Expected: a 40 point bar, and the function-key and media-key groups hold the
        // prebuilt items. Why: a fresh or set-aside file shows the bar as it is today.
        let defaults = ConfigDocument.defaults
        #expect(defaults.barHeight == 40)
        #expect(defaults.items(for: PrebuiltGroups.functionKeys.id) == PrebuiltGroups.functionKeys.items)
        #expect(defaults.items(for: PrebuiltGroups.mediaKeys.id) == PrebuiltGroups.mediaKeys.items)
    }

    @Test("a version 2 file with only its version uses the defaults for every section")
    func versionOnlyIsDefaults() {
        // Input: `{"version":2}`, with no section. Expected: the defaults. Why: every section that is missing takes its
        // default. The old `{}` is unusable now, because it has no version.
        #expect(ConfigFixtures.parse(#"{"version":2}"#) == .document(ConfigDocument.defaults))
    }

    @Test("a bar height inside 30 to 60 is kept as written")
    func keepsBarHeightInRange() throws {
        // Input: bar heights 30, 45 and 60 in the bar section. Expected: each is kept as written. Why: the height is read
        // from version 2's `bar.height`, and a version 1 `barHeight` is set aside instead.
        for height in [30, 45, 60] {
            let json = #"{"version":2,"bar":{"height":\#(height)}}"#
            let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
            #expect(document.barHeight == CGFloat(height))
        }
    }

    @Test("a bar height outside 30 to 60 warns and the bar uses 40 points")
    func warnsOnOutOfRangeBarHeight() throws {
        // Input: bar heights 10 and 100. Expected: each loads at 40 points. Why: an out of range height is a
        // bad scalar, so it warns and takes its default. The clamp stays for
        // values set in code.
        let low = try #require(
            ConfigFixtures.document(ConfigFixtures.parse(#"{"version":2,"bar":{"height":10}}"#)))
        #expect(low.barHeight == 40)
        let high = try #require(
            ConfigFixtures.document(ConfigFixtures.parse(#"{"version":2,"bar":{"height":100}}"#)))
        #expect(high.barHeight == 40)
    }

    @Test("the clamp function keeps values in 30 to 60")
    func clampFunction() {
        #expect(ConfigDocument.clampBarHeight(29.9) == 30)
        #expect(ConfigDocument.clampBarHeight(40) == 40)
        #expect(ConfigDocument.clampBarHeight(60.1) == 60)
    }

    @Test("a bar height that is not a number warns and the bar uses 40 points")
    func warnsOnTextBarHeight() {
        // Input: the text "tall" as the bar height. Expected: the file loads at 40 points, with a warning
        // that names the value. Why: a value of the wrong type is a bad scalar, so it warns and takes its
        // default.
        let json = #"{"version":2,"bar":{"height":"tall"}}"#
        #expect(ConfigFixtures.document(ConfigFixtures.parse(json))?.barHeight == 40)
        let messages = ConfigFixtures.warnings(ConfigFixtures.parse(json)).map(\.message)
        #expect(messages == ["bar.height 'tall' is not a number. This run uses 40."])
    }

    @Test("two items with the same id in one group are rejected, and the message names the id")
    func rejectsDuplicateIDsInALayer() {
        // Input: one group whose two spacers share the id `x`. Expected: unusable, and the message names `x`. Why: item
        // ids are unique within a group.
        let items = #"[{"type":"spacer","id":"x"},{"type":"spacer","id":"x"}]"#
        let group = ConfigFixtures.group(items: items)
        #expect(ConfigFixtures.reason(ConfigFixtures.readGroups(group))?.contains("'x'") == true)
    }

    @Test("the same item id may appear once in each of the two groups")
    func sameIDInTwoLayersIsAccepted() throws {
        // Input: two groups, function-keys and media-keys, that each hold a spacer with the id `x`. Expected: the file is
        // usable. Why: item ids are unique only within a group, so one id may appear in two groups.
        let spacer = #"[{"type":"spacer","id":"x"}]"#
        let first = ConfigFixtures.group(id: "function-keys", name: "Function Keys", items: spacer)
        let second = ConfigFixtures.group(id: "media-keys", name: "Media Keys", items: spacer)
        _ = try #require(ConfigFixtures.document(ConfigFixtures.readGroups(first + "," + second)))
    }

    @Test("an invalid item inside a group is reported with its own message")
    func reportsInvalidItem() {
        // Input: a group holding an item of type `carousel`. Expected: unusable, and the message names `carousel`. Why:
        // the item's own message is kept, as the version 1 reader kept it.
        let group = ConfigFixtures.group(items: #"[{"type":"carousel","id":"x"}]"#)
        #expect(ConfigFixtures.reason(ConfigFixtures.readGroups(group))?.contains("carousel") == true)
    }

    @Test("a document survives an encode and decode round trip")
    func roundTrips() throws {
        // Input: a document with a 52 point bar and the prebuilt groups. Expected: the bytes it writes read back as the
        // same document. Why: the writer and the reader agree on every section.
        let document = ConfigDocument(barHeight: 52, groups: PrebuiltGroups.all)
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }
}
