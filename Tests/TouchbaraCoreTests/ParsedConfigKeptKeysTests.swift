import Testing

@testable import TouchbaraCore

/// A config file a session writes back loses nothing when every warning of its read names a key this
/// version keeps, and nothing else: the kept keys are written back as they were read, and a warning
/// about a bad value names no key the file keeps, so such a value would be overwritten with its default.
/// `ParsedConfig.warnsOnlyOfKeptKeys` answers that one question, and the config owner asks it before it
/// writes a file over one a session edited. `ParsedConfig` has no such property today, so this file does
/// not compile yet, which is the red of the piece that adds it.
@Suite("A file whose warnings only name kept keys")
struct ParsedConfigKeptKeysTests {
    /// One unknown key in each of the five sections a kept key sits in: the top level, `bar`,
    /// `appearance`, `appearance.classic` and `appearance.glass`. Every value beside them is one the file
    /// allows, so no value warns.
    private static let fiveSections = #"""
        {"version":2,"note":"hello","bar":{"height":40,"shadow":true},
         "appearance":{"labels":true,"gloss":3,
         "classic":{"color":"#000000","opacity":1,"hue":"#123456"},
         "glass":{"tint":null,"wash":[1,2]}}}
        """#

    /// The five keys the file above keeps, one in each section.
    private static let fiveKept = KeptKeys(
        topLevel: ["note": .string("hello")], bar: ["shadow": .bool(true)],
        appearance: ["gloss": .number(3)], classic: ["hue": .string("#123456")],
        glass: ["wash": .array([.number(1), .number(2)])])

    /// Input: `{"version":2,"bar":{"height":40}}`, a valid file whose keys are all keys this version knows.
    /// Expected: true, and no warning at all. Why: writing such a file back loses nothing, so a clean file
    /// needs no kept key to answer the rule.
    @Test("a clean file warns of nothing else")
    func cleanFileWarnsOfNothingElse() throws {
        let parsed = try #require(WarningFixtures.parsed(#"{"version":2,"bar":{"height":40}}"#))
        #expect(parsed.warnings.isEmpty, "the file raises nothing")
        #expect(parsed.config.kept == .empty, "no key is kept")
        #expect(parsed.warnsOnlyOfKeptKeys, "no warning means nothing is lost")
    }

    /// Input: the file above, with one unknown key in each of the five sections. Expected: true, exactly
    /// five warnings, and all five keys kept. Why: each of those five sections keeps its unknown keys, so
    /// every warning of this read names a kept key and the file can be written back. The count is
    /// checked too, so the test really reads five kept-key warnings rather than one that stands for five.
    @Test("kept keys in every section are only kept keys")
    func keptKeysInEverySectionAreOnlyKeptKeys() throws {
        let parsed = try #require(WarningFixtures.parsed(Self.fiveSections))
        #expect(parsed.config.kept == Self.fiveKept, "each section keeps its unknown key")
        #expect(parsed.warnings.count == 5, "one warning per kept key")
        #expect(parsed.warnsOnlyOfKeptKeys, "every warning names a key the file keeps")
    }

    /// Input: `{"version":2,"bar":{"height":40,"returnSeconds":3}}`, where 3 is not one of the five values
    /// the file allows. Expected: false, with one warning about `bar.returnSeconds` and no kept key.
    /// Why: a bad value is not a kept key, so writing the file back would overwrite it with the default.
    @Test("bad returnSeconds is not a kept key")
    func badReturnSecondsIsNotAKeptKey() throws {
        let parsed = try #require(
            WarningFixtures.parsed(#"{"version":2,"bar":{"height":40,"returnSeconds":3}}"#))
        #expect(parsed.config.kept == .empty, "no key is kept")
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["bar.returnSeconds"], "the warning")
        #expect(!parsed.warnsOnlyOfKeptKeys, "a bad value is not a kept key")
    }

    /// Input: `{"version":2,"note":"kept","bar":{"height":500}}`, an unknown top level key beside a height
    /// outside the range the file allows. Expected: false, with a warning about `bar.height` and `note`.
    /// Why: only one of the two warnings names a kept key, and the other would be overwritten by the
    /// default height.
    @Test("bad value beside kept key is false")
    func badValueBesideKeptKeyIsFalse() throws {
        let parsed = try #require(
            WarningFixtures.parsed(#"{"version":2,"note":"kept","bar":{"height":500}}"#))
        #expect(parsed.config.kept.topLevel == ["note": .string("kept")], "the unknown key is kept")
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["bar.height", "note"], "the warnings")
        #expect(!parsed.warnsOnlyOfKeptKeys, "the bad height is not a kept key")
    }

    /// Input: `{"version":2,"groups":[{"id":"coding","name":"Coding","color":"red","items":[]}]}`,
    /// where `color` is a key no group uses. Expected: false, with one warning whose field is `groups`
    /// and no kept key. Why: a key inside a group or an item is not kept, so the next write drops it and
    /// the file is not written back unchanged.
    @Test("unknown key in a group is not kept")
    func unknownKeyInAGroupIsNotKept() throws {
        let json = #"{"version":2,"groups":[{"id":"coding","name":"Coding","color":"red","items":[]}]}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.kept == .empty, "a key in a group is not kept")
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"], "one warning names groups")
        #expect(!parsed.warnsOnlyOfKeptKeys, "a dropped key is a loss")
    }

    /// Input: `{"version":2,"bar":{"height":40,"returnSeconds":3},"bar.returnSeconds":"kept"}`, a
    /// top level key whose name is spelled like the setting it sits beside. Expected: false, with two
    /// warnings both about `bar.returnSeconds` and one kept key. Why: two warnings cannot answer one kept
    /// key, and the kept key here holds text, not the bad number the setting holds.
    @Test("kept key named like a setting does not hide a bad value")
    func keptKeyNamedLikeASettingDoesNotHideABadValue() throws {
        let json = #"{"version":2,"bar":{"height":40,"returnSeconds":3},"bar.returnSeconds":"kept"}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(
            parsed.config.kept.topLevel == ["bar.returnSeconds": .string("kept")], "the top level key")
        #expect(parsed.warnings.count == 2, "one warning for the key and one for the value")
        let fields = WarningFixtures.sortedFields(parsed.warnings)
        #expect(fields == ["bar.returnSeconds", "bar.returnSeconds"], "both warnings name one field")
        #expect(!parsed.warnsOnlyOfKeptKeys, "a repeated field is not the one kept key")
    }

    /// Input: `{"version":2,"bar":{"height":40},"<60 characters>":"hello"}`, an unknown top level key of
    /// 60 characters, which the reader cuts to 40 characters and "..." in its warning field.
    /// Expected: true, and the one warning names the cut name. Why: the rule cuts a kept key's field the
    /// way the reader does, so a long name still matches its own warning.
    @Test("long kept key name still matches")
    func longKeptKeyNameStillMatches() throws {
        let longKey = String(repeating: "note-", count: 12)
        let json = "{\"version\":2,\"bar\":{\"height\":40},\"\(longKey)\":\"hello\"}"
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(longKey.count == 60, "the name is longer than the 40 characters a message keeps")
        #expect(parsed.config.kept.topLevel == [longKey: .string("hello")], "the long key is kept")
        #expect(
            WarningFixtures.sortedFields(parsed.warnings) == [String(longKey.prefix(40)) + "..."],
            "the warning names the cut name")
        #expect(parsed.warnsOnlyOfKeptKeys, "the cut name is the kept key's own field")
    }
}
