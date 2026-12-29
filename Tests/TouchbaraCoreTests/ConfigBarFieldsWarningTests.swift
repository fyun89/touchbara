import Foundation
import Testing

@testable import TouchbaraCore

/// A value of the wrong kind, or one outside the values the file allows, in any of the five `bar` fields
/// warns and takes the default for this run. The file still loads, the key is not kept, and the warning names
/// the field it came from. The unknown keys of `bar` are kept beside the five known ones.
@Suite("Config bar fields: a wrong value warns and takes the default")
struct ConfigBarFieldsWarningTests {
    /// The file text with the five fields valid, plus one unknown key under `bar`.
    static let fiveFieldsAndOneUnknownKey = #"""
        {"version":2,"bar":{"mainView":"function-keys","appMainViews":{"com.apple.Safari":"web"},
         "appViewsTakeOver":false,"returnSeconds":30,"returnClicks":"2","shadow":true}}
        """#

    /// Checks that `parsed` holds one warning, that it names `field` and that its message says what the run
    /// uses, and that nothing was kept in `bar`. The message text is not pinned: the rule is the field,
    /// the default value and the empty kept keys, and `shown` names the value in a failure.
    private func oneWarningNaming(_ parsed: ParsedConfig, field: String, shown: String) throws {
        #expect(parsed.warnings.map(\.field) == [field], "\(shown)")
        let message = try #require(parsed.warnings.first?.message)
        #expect(message.contains("This run uses"), "\(shown)")
        #expect(parsed.config.kept.bar.isEmpty, "\(shown)")
    }

    /// Input: mainView set to 5, to "Not An Id", to empty text and to true. Expected: each file loads with
    /// no main view, one warning names `bar.mainView` and says what this run uses, and nothing is kept. Why:
    /// mainView holds a group id, so any other value is a bad scalar and takes the default. Today
    /// the key is kept and the warning names `bar`.
    @Test("a wrong mainView warns and takes the default")
    func wrongMainViewWarns() throws {
        // A number, text that is not a group id, empty text and a boolean.
        let wrong = ["5", "\"Not An Id\"", "\"\"", "true"]
        for value in wrong {
            let json = #"{"version":2,"bar":{"mainView":\#(value)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.mainView == nil, "\(value)")
            try oneWarningNaming(parsed, field: "bar.mainView", shown: value)
        }
    }

    /// Input: appMainViews set to "x", to [1,2] and to an object whose member is not a string. Expected: each
    /// file loads with no app view, one warning names `bar.appMainViews` and says what this run uses, and
    /// nothing is kept. Why: the whole field takes the default when any part of it is wrong, so a hand edit
    /// cannot half apply. Today the key is kept and the warning names `bar`.
    @Test("a wrong appMainViews warns and takes the default")
    func wrongAppMainViewsWarns() throws {
        // Text, a list of numbers, and an object whose value is a number.
        let wrong = ["\"x\"", "[1,2]", "{\"com.apple.Safari\": 3}"]
        for value in wrong {
            let json = #"{"version":2,"bar":{"appMainViews":\#(value)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.appMainViews.isEmpty, "\(value)")
            try oneWarningNaming(parsed, field: "bar.appMainViews", shown: value)
        }
    }

    /// Input: appMainViews set to an object with one member that is text, "com.apple.Safari": "web", and
    /// one member that is a number, "com.example.x": 3. Expected: the file loads with no app view, one
    /// warning names `bar.appMainViews` and says what this run uses, and nothing is kept. Why: the whole
    /// field takes the default when any member is wrong, so the good member is not kept either. A reader
    /// that kept it would half apply the map, which the rule forbids.
    @Test("one wrong member of appMainViews makes the whole field take the default")
    func oneWrongAppMainViewsMemberTakesTheWholeDefault() throws {
        // An object with one member that is text and one member that is a number.
        let value = #"{"com.apple.Safari": "web", "com.example.x": 3}"#
        let json = #"{"version":2,"bar":{"appMainViews":\#(value)}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.appMainViews.isEmpty, "\(value)")
        try oneWarningNaming(parsed, field: "bar.appMainViews", shown: value)
    }

    /// Input: appViewsTakeOver set to "yes" and to 1. Expected: each file loads with take-over on, one
    /// warning names `bar.appViewsTakeOver` and says what this run uses, and nothing is kept. Why: the
    /// field is true or false, so any other value is a bad scalar. A null value is no wrong value,
    /// so it is not in this list; the null case is its own test. Today the key is kept and warned about.
    @Test("a wrong appViewsTakeOver warns and takes the default")
    func wrongAppViewsTakeOverWarns() throws {
        // Text and a number.
        let wrong = ["\"yes\"", "1"]
        for value in wrong {
            let json = #"{"version":2,"bar":{"appViewsTakeOver":\#(value)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.appViewsTakeOver == true, "\(value)")
            try oneWarningNaming(parsed, field: "bar.appViewsTakeOver", shown: value)
        }
    }

    /// Input: returnSeconds set to 8, 0, "10", true and 5.5. Expected: each file loads at 5 seconds, one
    /// warning names `bar.returnSeconds` and says what this run uses, and nothing is kept. Why: the field
    /// takes one of 5, 7, 10, 30 and 60, so a number outside that set, text and a boolean are all bad
    /// scalars. Today the key is kept and the warning names `bar`.
    @Test("a wrong returnSeconds warns and takes the default")
    func wrongReturnSecondsWarns() throws {
        // Two numbers outside the set, the number 10 as text, a boolean and a number with a fraction.
        let wrong = ["8", "0", "\"10\"", "true", "5.5"]
        for value in wrong {
            let json = #"{"version":2,"bar":{"returnSeconds":\#(value)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.returnSeconds == 5, "\(value)")
            try oneWarningNaming(parsed, field: "bar.returnSeconds", shown: value)
        }
    }

    /// Input: returnClicks set to "3", to "Timer", to 1 and to true. Expected: each file loads with one
    /// click, one warning names `bar.returnClicks` and says what this run uses, and nothing is kept. Why:
    /// the field takes one of off, 1, 2 and timer, and the words are written as they are, so "3" and
    /// "Timer" are wrong and so are a number and a boolean. Today the key is kept and warned about.
    @Test("a wrong returnClicks warns and takes the default")
    func wrongReturnClicksWarns() throws {
        // A number as text, a word with another capital letter, a number and a boolean.
        let wrong = ["\"3\"", "\"Timer\"", "1", "true"]
        for value in wrong {
            let json = #"{"version":2,"bar":{"returnClicks":\#(value)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.returnClicks == .one, "\(value)")
            try oneWarningNaming(parsed, field: "bar.returnClicks", shown: value)
        }
    }

    /// Input: the five fields with valid values and the unknown key `shadow` beside them. Expected: the
    /// five fields hold their values, `shadow` is kept and one warning names `bar.shadow`. Why: a key this
    /// version knows is a field, so only the unknown key is kept and named. Today the five keys are
    /// unknown too, so all six are kept and named.
    @Test("unknown keys under bar are still kept next to the five known keys")
    func unknownKeysAreKeptNextToTheKnownFields() throws {
        let parsed = try #require(WarningFixtures.parsed(Self.fiveFieldsAndOneUnknownKey))
        #expect(parsed.config.kept.bar == ["shadow": .bool(true)])
        #expect(parsed.warnings.map(\.field) == ["bar.shadow"])
        #expect(parsed.config.mainView == GroupID("function-keys"))
        #expect(parsed.config.appMainViews == ["com.apple.Safari": "web"])
        #expect(parsed.config.appViewsTakeOver == false)
        #expect(parsed.config.returnSeconds == 30)
        #expect(parsed.config.returnClicks == .two)
    }

    /// Input: the file text above, read, written again by `encoded()` and read again. Expected: the second
    /// read gives the same five fields, keeps `shadow` and names it once. Why: a save writes the fields back
    /// and keeps the unknown key, so a hand addition survives a save and is named once more, never twice.
    /// Today the first read already keeps the five fields, so the second read names all six.
    @Test("a document with the fields keeps an unknown bar key through a save")
    func unknownBarKeySurvivesASave() throws {
        let parsed = try #require(WarningFixtures.parsed(Self.fiveFieldsAndOneUnknownKey))
        let data = try parsed.config.encoded()
        let again = try #require(WarningFixtures.parsedFile(data))
        #expect(again.config.kept.bar == ["shadow": .bool(true)])
        #expect(again.config.mainView == GroupID("function-keys"))
        #expect(again.config.appMainViews == ["com.apple.Safari": "web"])
        #expect(again.config.appViewsTakeOver == false)
        #expect(again.config.returnSeconds == 30)
        #expect(again.config.returnClicks == .two)
        #expect(again.warnings.map(\.field) == ["bar.shadow"])
    }
}
