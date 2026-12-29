import Foundation
import Testing

@testable import TouchbaraCore

/// A bad scalar in a version 2 file warns and takes its default for this run. The file still
/// loads, and the bad value is not applied.
@Suite("Config file reader: a bad scalar warns and takes its default (version 2)")
struct ConfigReaderScalarWarningTests {
    /// Input: `{"version":2,"bar":{"height":"tall"}}`. Expected: the file loads at the 40 point
    /// default, with one warning that names the field and the value. Why: a bad value is never a
    /// reason to refuse the whole file.
    @Test("a height that is not a number warns and the file loads at 40 points")
    func heightThatIsNotANumberWarns() throws {
        let json = #"{"version":2,"bar":{"height":"tall"}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.barHeight == 40)
        let expected = "bar.height 'tall' is not a number. This run uses 40."
        #expect(parsed.warnings == [ConfigWarning(field: "bar.height", message: expected)])
    }

    /// Input: heights 100 and 10, outside 30 to 60. Expected: each file loads at 40 points with one
    /// warning that says the height is outside the range. Why: an out of range height is a bad
    /// scalar, so it takes the default. The clamp to the nearest end stays the rule for
    /// values set in code (`ConfigDocument.clampBarHeight`).
    @Test("a height outside 30 to 60 warns and the file loads at 40 points")
    func heightOutsideTheRangeWarns() throws {
        let cases = [
            ("100", #"{"version":2,"bar":{"height":100}}"#),
            ("10", #"{"version":2,"bar":{"height":10}}"#)
        ]
        for (value, json) in cases {
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.barHeight == 40, "\(json)")
            let expected = "bar.height \(value) is outside 30 to 60. This run uses 40."
            #expect(WarningFixtures.sortedMessages(parsed.warnings) == [expected], "\(json)")
        }
    }

    /// Input: heights 30 and 60, the two ends of the range. Expected: both load with no warning.
    /// Why: the range includes both ends, as the opacity range does.
    @Test("the two ends of the height range, 30 and 60, load with no warning")
    func heightEndsLoadWithoutWarning() throws {
        for height in ["30", "60"] {
            let json = #"{"version":2,"bar":{"height":\#(height)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.warnings.isEmpty, "height \(height)")
        }
    }

    /// Input: `{"version":2,"appearance":{"style":"dark"}}`. Expected: the bar uses the classic
    /// style, and a warning names the style. Why: a style that is neither classic nor glass is a
    /// bad scalar.
    @Test("a style that is not classic or glass warns and the bar uses classic")
    func badStyleWarns() throws {
        let json = #"{"version":2,"appearance":{"style":"dark"}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.appearance.style == .classic)
        let expected = "appearance.style 'dark' is not classic or glass. This run uses classic."
        #expect(parsed.warnings == [ConfigWarning(field: "appearance.style", message: expected)])
    }

    /// Input: classic colours `1E90FF` (no hash), `#12345` (too short) and `#GGGGGG` (not
    /// hexadecimal). Expected: each warns and the bar uses black. Why: a colour that is not
    /// `#RRGGBB` is a bad scalar.
    @Test("a classic colour that is not #RRGGBB warns and the bar uses black")
    func badClassicColourWarns() throws {
        for value in ["1E90FF", "#12345", "#GGGGGG"] {
            let json = #"{"version":2,"appearance":{"classic":{"color":"\#(value)"}}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            let black = HexColor(red: 0, green: 0, blue: 0)
            #expect(parsed.config.appearance.classicColor == black, "\(value)")
            let reason = "is not a colour in the form #RRGGBB. This run uses #000000."
            let expected = "appearance.classic.color '\(value)' \(reason)"
            #expect(WarningFixtures.sortedMessages(parsed.warnings) == [expected], "\(value)")
        }
    }

    /// Input: classic opacities 0.29 and 1.01, outside 0.3 to 1. Expected: each warns and the bar
    /// uses 1. Why: an opacity outside its range is a bad scalar.
    @Test("a classic opacity outside 0.3 to 1 warns and the bar uses 1")
    func opacityOutsideTheRangeWarns() throws {
        for value in ["0.29", "1.01"] {
            let json = #"{"version":2,"appearance":{"classic":{"opacity":\#(value)}}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.appearance.classicOpacity == 1, "\(value)")
            let expected = "appearance.classic.opacity \(value) is outside 0.3 to 1. This run uses 1."
            #expect(WarningFixtures.sortedMessages(parsed.warnings) == [expected], "\(value)")
        }
    }

    /// Input: classic opacities 0.3 and 1, the two ends of the range. Expected: both load with no
    /// warning. Why: the range includes both ends.
    @Test("the two ends of the opacity range, 0.3 and 1, load with no warning")
    func opacityEndsLoadWithoutWarning() throws {
        for value in ["0.3", "1"] {
            let json = #"{"version":2,"appearance":{"classic":{"opacity":\#(value)}}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.warnings.isEmpty, "opacity \(value)")
        }
    }

    /// Input: `{"version":2,"appearance":{"classic":{"opacity":"0.5"}}}`. Expected: the bar uses
    /// opacity 1, and the warning says the value is not a number. Why: a value of the wrong type
    /// is a bad scalar too.
    @Test("an opacity that is text warns and the bar uses 1")
    func opacityThatIsTextWarns() throws {
        let json = #"{"version":2,"appearance":{"classic":{"opacity":"0.5"}}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.appearance.classicOpacity == 1)
        let expected = "appearance.classic.opacity '0.5' is not a number. This run uses 1."
        #expect(parsed.warnings == [ConfigWarning(field: "appearance.classic.opacity", message: expected)])
    }

    /// Input: `{"version":2,"appearance":{"glass":{"tint":"orange"}}}`. Expected: the glass has no
    /// tint, and a warning names the tint. Why: a tint that is not `#RRGGBB` is a bad scalar.
    @Test("a glass tint that is not #RRGGBB warns and the glass has no tint")
    func badGlassTintWarns() throws {
        let json = #"{"version":2,"appearance":{"glass":{"tint":"orange"}}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.appearance.glassTint == nil)
        let reason = "is not a colour in the form #RRGGBB. This run uses no tint."
        let expected = "appearance.glass.tint 'orange' \(reason)"
        #expect(parsed.warnings == [ConfigWarning(field: "appearance.glass.tint", message: expected)])
    }

    /// Input: `{"version":2,"appearance":{"labels":"yes"}}`. Expected: the labels show, and a
    /// warning names the value. Why: labels are true or false, and a bad value takes the default.
    @Test("labels that are not true or false warn and the labels show")
    func badLabelsWarn() throws {
        let json = #"{"version":2,"appearance":{"labels":"yes"}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.appearance.labels == true)
        let expected = "appearance.labels 'yes' is not true or false. This run shows labels."
        #expect(parsed.warnings == [ConfigWarning(field: "appearance.labels", message: expected)])
    }

    /// Input: `{"version":2,"integrations":[]}`. Expected: the file loads with an empty
    /// integrations section, and a warning says it is not an object. Why: integrations is reserved
    /// as an object, and a wrong type is a bad scalar.
    @Test("integrations that is not an object warns and the file loads with an empty section")
    func integrationsThatIsNotAnObjectWarns() throws {
        let parsed = try #require(WarningFixtures.parsed(#"{"version":2,"integrations":[]}"#))
        #expect(parsed.config.integrations.isEmpty)
        let expected = "integrations is not an object. This run uses the default."
        #expect(parsed.warnings == [ConfigWarning(field: "integrations", message: expected)])
    }

    /// Input: a bad height and a bad labels value, next to good style, tint and opacity values.
    /// Expected: the bad values take their defaults, the good ones apply, and each bad value has
    /// its own warning. Why: one bad value never discards the others in the same file.
    @Test("each bad value warns on its own, and the good values in the same file still apply")
    func badValuesDoNotDiscardGoodOnes() throws {
        let json = #"""
            {"version":2,"bar":{"height":"tall"},
             "appearance":{"style":"glass","labels":"yes","glass":{"tint":"#FF8800"},
              "classic":{"opacity":0.5}}}
            """#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.barHeight == 40)
        #expect(parsed.config.appearance.style == .glass)
        #expect(parsed.config.appearance.glassTint == HexColor(red: 255, green: 136, blue: 0))
        #expect(parsed.config.appearance.classicOpacity == 0.5)
        #expect(parsed.config.appearance.labels == true)
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["appearance.labels", "bar.height"])
    }

    /// Input: a style of 10,000 `x` characters. Expected: one warning whose text shows the first 40
    /// characters, then three dots, and is under 150 characters. Why: a value echoed in a message
    /// is cut, so a hand-edited file cannot fill the menu or the notice with its text.
    @Test("a bad value is cut to 40 characters and three dots in its warning")
    func longBadValueIsCut() throws {
        let long = String(repeating: "x", count: 10_000)
        let json = #"{"version":2,"appearance":{"style":"\#(long)"}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        let cut = String(repeating: "x", count: 40)
        let expected = "appearance.style '\(cut)...' is not classic or glass. This run uses classic."
        #expect(parsed.warnings == [ConfigWarning(field: "appearance.style", message: expected)])
        #expect((parsed.warnings.first?.message.count ?? 0) < 150)
    }

    /// Input: a group whose symbol names no icon. Expected: the file loads with no warning, and the
    /// symbol is kept as it was written. Why: no symbol check is made, and an unknown name draws no icon.
    @Test("a group symbol that names no icon loads with no warning")
    func unknownGroupSymbolLoadsWithoutWarning() throws {
        let group = #"{"id":"coding","name":"Coding","symbol":"no-such-icon","items":[]}"#
        let parsed = try #require(WarningFixtures.parsed(#"{"version":2,"groups":[\#(group)]}"#))
        #expect(parsed.warnings.isEmpty)
        #expect(parsed.config.groups.first?.symbol == "no-such-icon")
    }

    /// Input: `{"version":2}`. Expected: the defaults, no warning and no kept keys. Why: a file with
    /// no problem is read as it always was, so nothing is warned about and nothing is kept.
    @Test("a file with no problem has no warnings and keeps no keys")
    func cleanFileHasNoWarningsAndNoKeptKeys() throws {
        let parsed = try #require(WarningFixtures.parsed(#"{"version":2}"#))
        #expect(parsed.warnings.isEmpty)
        #expect(parsed.config == ConfigDocument.defaults)
        #expect(parsed.config.kept == .empty)
    }
}
