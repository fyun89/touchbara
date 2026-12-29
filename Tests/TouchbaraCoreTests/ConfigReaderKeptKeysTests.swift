import Foundation
import Testing

@testable import TouchbaraCore

/// A key this version does not use is kept as it was read, so the next save writes it back, and
/// it is named once in a warning. Keys inside a group, an item, or the classic and glass settings
/// are not kept.
@Suite("Config file reader: unknown keys are kept or named (version 2)")
struct ConfigReaderKeptKeysTests {
    /// Input: `{"version":2,"note":"hello"}`. Expected: the key is kept at the top level, and one
    /// warning names it. Why: an unknown top level key is kept and named once.
    @Test("an unknown top level key is kept as written and named in one warning")
    func unknownTopLevelKeyIsKept() throws {
        let parsed = try #require(WarningFixtures.parsed(#"{"version":2,"note":"hello"}"#))
        #expect(parsed.config.kept.topLevel == ["note": .string("hello")])
        #expect(parsed.config.kept.bar.isEmpty)
        #expect(parsed.config.kept.appearance.isEmpty)
        let message = "note is not a setting this version knows. It is kept as it is and not used."
        #expect(parsed.warnings == [ConfigWarning(field: "note", message: message)])
    }

    /// Input: an unknown key inside `bar` and one inside `appearance`. Expected: each is kept at its
    /// own level, and each is named once. Why: the bar and appearance sections keep their unknown keys too.
    @Test("unknown keys inside bar and appearance are kept at their own level, each named once")
    func unknownKeysInBarAndAppearanceAreKept() throws {
        let json = #"{"version":2,"bar":{"height":40,"shadow":1},"appearance":{"labels":true,"shadow":true}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.kept.bar == ["shadow": .number(1)])
        #expect(parsed.config.kept.appearance == ["shadow": .bool(true)])
        #expect(parsed.config.kept.topLevel.isEmpty)
        let sorted = parsed.warnings.sorted { $0.field < $1.field }
        #expect(
            sorted == [
                ConfigWarning(
                    field: "appearance.shadow",
                    message: "appearance.shadow is not a setting this version knows. "
                        + "It is kept as it is and not used."),
                ConfigWarning(
                    field: "bar.shadow",
                    message: "bar.shadow is not a setting this version knows. "
                        + "It is kept as it is and not used.")
            ])
    }

    /// Input: unknown keys inside a group, an item, the classic settings and the glass settings.
    /// Expected: the group and item keys are not kept, and one warning says so, however many there
    /// are. The classic and glass keys are kept, and each is named once. Why: groups and items are
    /// written from fixed keys, so their unknown keys are not kept. The classic and glass settings
    /// keep their unknown keys like the other sections do.
    @Test(
        "unknown keys in groups and items are not kept, and in the classic and glass settings they are kept")
    func unknownKeysInGroupsItemsAndAppearanceSections() throws {
        let json = #"""
            {"version":2,
             "appearance":{"classic":{"color":"#000000","shadow":1},"glass":{"tint":null,"x":2}},
             "groups":[{"id":"coding","name":"Coding","color":"red","items":[
               {"type":"spacer","id":"gap","extra":true},{"type":"spacer","id":"gap2","extra":false}]}]}
            """#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.kept == KeptKeys(classic: ["shadow": .number(1)], glass: ["x": .number(2)]))
        let classicMessage =
            "appearance.classic.shadow is not a setting this version knows. "
            + "It is kept as it is and not used."
        let glassMessage =
            "appearance.glass.x is not a setting this version knows. It is kept as it is and not used."
        let groupsMessage =
            "groups and items have keys this version does not know. "
            + "They are not kept, so the next save drops them."
        let expected = [
            ConfigWarning(field: "appearance.classic.shadow", message: classicMessage),
            ConfigWarning(field: "appearance.glass.x", message: glassMessage),
            ConfigWarning(field: "groups", message: groupsMessage)
        ]
        #expect(parsed.warnings.sorted { $0.field < $1.field } == expected)
    }

    /// Input: an unknown key at the top level, inside `bar`, and inside a group. Expected: each is
    /// kept or named, and the file still loads. Why: the kinds of unknown key do not hide one
    /// another.
    @Test("unknown keys at several levels are all kept or named, and the file still loads")
    func unknownKeysAtSeveralLevelsAreAllNamed() throws {
        let json = #"""
            {"version":2,"note":"hello","bar":{"shadow":1},
             "groups":[{"id":"coding","name":"Coding","color":"red","items":[]}]}
            """#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.kept.topLevel == ["note": .string("hello")])
        #expect(parsed.config.kept.bar == ["shadow": .number(1)])
        #expect(parsed.warnings.count == 3)
    }
}
