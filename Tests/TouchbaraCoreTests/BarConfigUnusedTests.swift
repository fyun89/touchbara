import Foundation
import Testing

@testable import TouchbaraCore

@Suite("Unused items in the config")
struct BarConfigUnusedTests {
    @Test("the defaults hold no unused items")
    func defaultsHaveNoUnusedItems() {
        #expect(ConfigDocument.defaults.unused.isEmpty)
    }

    @Test("a version 2 file without an unused key loads with no unused items and the defaults")
    func versionTwoWithoutUnusedLoadsEmpty() throws {
        // Input: `{"version":2}`, with no unused key. Expected: no unused items, and the defaults. Why: a missing section
        // takes its default. The old `{}` is unusable now, because it has no version.
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(#"{"version":2}"#)))
        #expect(document.unused.isEmpty)
        #expect(document == ConfigDocument.defaults)
    }

    @Test("unused items are read from the file")
    func readsUnusedFromFile() throws {
        // Input: one spacer in unused, in a version 2 file. Expected: the spacer is read. Why: unused items are read from
        // the file.
        let json = #"{"version":2,"unused":[{"type":"spacer","id":"gap"}]}"#
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
        #expect(document.unused == [BarItem(id: "gap", kind: .spacer)])
    }

    @Test("unused items survive an encode and decode round trip")
    func unusedRoundTrips() throws {
        // Input: a config with one button in unused. Expected: the written bytes read back as the same config. Why: unused
        // items come back unchanged after a save.
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            unused: [EditFixtures.button("x-app", title: "App")])
        let data = try config.encoded()
        let decoded = try #require(ConfigFixtures.document(ConfigParser.parse(data)))
        #expect(decoded.unused == config.unused)
        #expect(decoded == config)
    }

    @Test("an empty unused list is written, since every save writes every section")
    func emptyUnusedIsWritten() throws {
        // Input: the defaults, which have no unused items. Expected: the written file has an unused key
        // holding an empty list. Why: every save writes every section, so an empty list is written too. This
        // test flips on purpose.
        let data = try ConfigDocument.defaults.encoded()
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let unused = try #require(object["unused"] as? [Any])
        #expect(unused.isEmpty)
    }

    @Test("unused may hold two items with the same id")
    func unusedMayRepeatIDs() throws {
        // Input: two spacers with the id `gap` in unused. Expected: both are read. Why: unused may repeat ids, as it did in
        // version 1.
        let json = #"{"version":2,"unused":[{"type":"spacer","id":"gap"},{"type":"spacer","id":"gap"}]}"#
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
        #expect(document.unused.count == 2)
    }

    @Test("an invalid item in unused is reported with its own message")
    func reportsInvalidUnusedItem() {
        // Input: an item of type `carousel` in unused. Expected: unusable, and the message names `carousel`. Why: the
        // item's own message is kept.
        let json = #"{"version":2,"unused":[{"type":"carousel","id":"x"}]}"#
        #expect(ConfigFixtures.reason(ConfigFixtures.parse(json))?.contains("carousel") == true)
    }

    @Test("unused takes part in equality")
    func unusedIsCompared() {
        // Input: the defaults, and the same with one spacer in unused. Expected: the two are not equal. Why: a change to
        // unused is a change to the config.
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items, unused: [EditFixtures.spacer("gap")])
        #expect(config != ConfigDocument.defaults)
    }
}
