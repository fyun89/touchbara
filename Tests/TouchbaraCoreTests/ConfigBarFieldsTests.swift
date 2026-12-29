import Foundation
import Testing

@testable import TouchbaraCore

/// The five fields the config file holds under `bar` beside the height: mainView, appMainViews,
/// appViewsTakeOver, returnSeconds and returnClicks. Each round-trips through `encoded()` and
/// `ConfigParser.parse`, an absent or null field takes its default with no warning, and a field is written
/// only when its value is not the default.
@Suite("Config bar fields: mainView, appMainViews, appViewsTakeOver, returnSeconds, returnClicks")
struct ConfigBarFieldsTests {
    /// A document that names one app view, for the loop that writes one field at a time.
    private static let oneAppView = ConfigDocument(
        groups: PrebuiltGroups.all, appMainViews: ["com.apple.Safari": "web"])

    /// The bytes `document` writes as a JSON object, read without the reader, so a test reads the bytes the
    /// writer gave rather than what a read gives back.
    private func fileObject(_ document: ConfigDocument) throws -> [String: Any] {
        let data = try document.encoded()
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    /// The `bar` object the writer writes for `document`.
    private func barObject(_ document: ConfigDocument) throws -> [String: Any] {
        let file = try fileObject(document)
        return try #require(file["bar"] as? [String: Any])
    }

    /// Input: a document whose mainView is media-keys, written and read again. Expected: media-keys comes
    /// back. Why: mainView is a field of `bar`, so a save writes the key and the reader reads it. Today the
    /// writer writes no such key and the reader reads none, so nil comes back.
    @Test("mainView round-trips")
    func mainViewRoundTrips() throws {
        let document = ConfigDocument(groups: PrebuiltGroups.all, mainView: GroupID("media-keys")!)
        let data = try document.encoded()
        let parsed = try #require(WarningFixtures.parsedFile(data))
        #expect(parsed.config.mainView == GroupID("media-keys"))
    }

    /// Input: a document whose appMainViews names the web view of Safari and the shell view of Terminal.
    /// Expected: the same two members come back. Why: appMainViews is an object of strings in `bar`, so a
    /// save writes every member and the reader reads them all. Today it comes back empty.
    @Test("appMainViews round-trips")
    func appMainViewsRoundTrips() throws {
        let views = ["com.apple.Safari": "web", "com.apple.Terminal": "shell"]
        let document = ConfigDocument(groups: PrebuiltGroups.all, appMainViews: views)
        let data = try document.encoded()
        let parsed = try #require(WarningFixtures.parsedFile(data))
        #expect(parsed.config.appMainViews == views)
    }

    /// Input: a document whose appViewsTakeOver is false. Expected: false comes back. Why: the field is a
    /// boolean in `bar` whose default is true, so a save that left the value out would change what the app
    /// does. Today true comes back.
    @Test("appViewsTakeOver false round-trips")
    func appViewsTakeOverFalseRoundTrips() throws {
        let document = ConfigDocument(groups: PrebuiltGroups.all, appViewsTakeOver: false)
        let data = try document.encoded()
        let parsed = try #require(WarningFixtures.parsedFile(data))
        #expect(parsed.config.appViewsTakeOver == false)
    }

    /// Input: returnSeconds 5, 7, 10, 30 and 60, the five values the file allows. Expected: each comes
    /// back as it was written. Why: the field is one value from a fixed set, so every allowed value must
    /// survive a save. Today only the default 5 comes back, since the writer writes no key.
    @Test("each returnSeconds choice round-trips")
    func eachReturnSecondsChoiceRoundTrips() throws {
        for seconds in [5, 7, 10, 30, 60] {
            let document = ConfigDocument(groups: PrebuiltGroups.all, returnSeconds: seconds)
            let data = try document.encoded()
            let parsed = try #require(WarningFixtures.parsedFile(data))
            #expect(parsed.config.returnSeconds == seconds, "returnSeconds \(seconds)")
        }
    }

    /// Input: returnClicks off, 1, 2 and timer, the four values the file allows. Expected: each comes
    /// back as it was written. Why: the field is one word from a fixed set, so every allowed word must
    /// survive a save. Today only the default `1` comes back, so off, 2 and timer come back as `1`.
    @Test("each returnClicks choice round-trips")
    func eachReturnClicksChoiceRoundTrips() throws {
        for clicks in [ReturnClicks.off, .one, .two, .timer] {
            let document = ConfigDocument(groups: PrebuiltGroups.all, returnClicks: clicks)
            let data = try document.encoded()
            let parsed = try #require(WarningFixtures.parsedFile(data))
            #expect(parsed.config.returnClicks == clicks, "returnClicks \(clicks.rawValue)")
        }
    }

    /// Input: `{"version":2,"bar":{"height":40}}`, which names none of the five fields. Expected: the five
    /// defaults, no warning and no kept key. Why: an absent field takes its default and is no problem in the
    /// file, so nothing is warned about and nothing is kept.
    @Test("absent fields take the defaults with no warning")
    func absentFieldsTakeTheDefaults() throws {
        let json = #"{"version":2,"bar":{"height":40}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.mainView == nil)
        #expect(parsed.config.appMainViews.isEmpty)
        #expect(parsed.config.appViewsTakeOver == true)
        #expect(parsed.config.returnSeconds == 5)
        #expect(parsed.config.returnClicks == .one)
        #expect(parsed.warnings.isEmpty)
        #expect(parsed.config.kept.bar.isEmpty)
    }

    /// Input: the five fields of one file, each set to null. Expected: the five defaults, no warning and
    /// no kept key. Why: a null value takes its default with no warning, as a missing one does, and a key
    /// the reader uses is never kept. Today the five keys are unknown, so each is kept and named.
    @Test("null fields take the defaults with no warning")
    func nullFieldsTakeTheDefaults() throws {
        let json = #"""
            {"version":2,"bar":{"mainView":null,"appMainViews":null,"appViewsTakeOver":null,
             "returnSeconds":null,"returnClicks":null}}
            """#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.mainView == nil)
        #expect(parsed.config.appMainViews.isEmpty)
        #expect(parsed.config.appViewsTakeOver == true)
        #expect(parsed.config.returnSeconds == 5)
        #expect(parsed.config.returnClicks == .one)
        #expect(parsed.warnings.isEmpty)
        #expect(parsed.config.kept.bar.isEmpty)
    }

    /// Input: a document with all five fields set to their defaults, each named in the call. Expected: the
    /// written `bar` object holds exactly the key `height`. Why: a field is written only when it is not the
    /// default, so a plain config file stays as short as it is today.
    @Test("defaults are not written")
    func defaultsAreNotWritten() throws {
        let document = ConfigDocument(
            groups: PrebuiltGroups.all,
            mainView: nil,
            appMainViews: [:],
            appViewsTakeOver: true,
            returnSeconds: 5,
            returnClicks: .one)
        let bar = try barObject(document)
        #expect(Set(bar.keys) == ["height"])
    }

    /// Input: one document with all five fields set to a value that is not the default. Expected: the
    /// written `bar` object holds exactly the keys height, mainView, appMainViews, appViewsTakeOver,
    /// returnSeconds and returnClicks, each holding its JSON type: a string, an object of strings, a false
    /// boolean, the number 10 and the string timer. Why: a save writes each field as the file format
    /// defines it, so the app and a hand edit agree. Today only height is written.
    @Test("a value that is not the default is written, with its JSON type")
    func nonDefaultValuesAreWrittenWithTheirType() throws {
        let document = ConfigDocument(
            groups: PrebuiltGroups.all,
            mainView: GroupID("media-keys")!,
            appMainViews: ["com.apple.Safari": "web"],
            appViewsTakeOver: false,
            returnSeconds: 10,
            returnClicks: .timer)
        let bar = try barObject(document)
        let written: Set<String> = [
            "height", "mainView", "appMainViews", "appViewsTakeOver", "returnSeconds", "returnClicks"
        ]
        #expect(Set(bar.keys) == written)
        #expect(bar["mainView"] as? String == "media-keys")
        #expect(bar["appMainViews"] as? [String: String] == ["com.apple.Safari": "web"])
        #expect(bar["appViewsTakeOver"] as? Bool == false)
        #expect(bar["returnSeconds"] as? Int == 10)
        #expect(bar["returnClicks"] as? String == "timer")
    }

    /// Input: five documents, each with one of the five fields set to a value that is not the default.
    /// Expected: each written `bar` object holds exactly the keys height and that field. Why: only the
    /// field that differs from its default is written, so a file that sets one field keeps the other four
    /// out. Today only height is written, for all five.
    @Test("only the field that differs is written")
    func onlyTheFieldThatDiffersIsWritten() throws {
        let documents: [(key: String, document: ConfigDocument)] = [
            ("mainView", ConfigDocument(groups: PrebuiltGroups.all, mainView: GroupID("media-keys")!)),
            ("appMainViews", Self.oneAppView),
            ("appViewsTakeOver", ConfigDocument(groups: PrebuiltGroups.all, appViewsTakeOver: false)),
            ("returnSeconds", ConfigDocument(groups: PrebuiltGroups.all, returnSeconds: 10)),
            ("returnClicks", ConfigDocument(groups: PrebuiltGroups.all, returnClicks: .timer))
        ]
        for (key, document) in documents {
            let bar = try barObject(document)
            #expect(Set(bar.keys) == Set(["height", key]), "bar keys for \(key)")
        }
    }

    /// Input: a file whose `bar` holds all five fields with valid values. Expected: the file reads as a
    /// document with no warning, the five fields hold their values and no key is kept. Why: a field this
    /// version knows is read as a field, so it is never kept and never warned about. Today the five keys
    /// are kept and named.
    @Test("a file with all five fields loads with no warning and no kept key")
    func allFiveFieldsLoadWithoutWarning() throws {
        let json = #"""
            {"version":2,"bar":{"mainView":"function-keys","appMainViews":{"com.apple.Safari":"web"},
             "appViewsTakeOver":false,"returnSeconds":30,"returnClicks":"2"}}
            """#
        let result = WarningFixtures.read(json)
        guard case .document(let config) = result else {
            Issue.record("expected a file with no warning, got \(result)")
            return
        }
        #expect(config.kept.bar.isEmpty)
        #expect(config.mainView == GroupID("function-keys"))
        #expect(config.appMainViews == ["com.apple.Safari": "web"])
        #expect(config.appViewsTakeOver == false)
        #expect(config.returnSeconds == 30)
        #expect(config.returnClicks == .two)
    }

    /// Input: `{"version":2,"bar":{"shadow":true}}`. Expected: the unknown key is kept and one warning
    /// names `bar.shadow`. Why: a key this version does not use is kept and named once, however many
    /// fields the `bar` section holds. This is the rule the five fields must not change.
    @Test("an unknown key under bar alone is still kept")
    func unknownKeyUnderBarAloneIsKept() throws {
        let json = #"{"version":2,"bar":{"shadow":true}}"#
        let parsed = try #require(WarningFixtures.parsed(json))
        #expect(parsed.config.kept.bar == ["shadow": .bool(true)])
        let kept = "bar.shadow is not a setting this version knows. It is kept as it is and not used."
        #expect(parsed.warnings == [ConfigWarning(field: "bar.shadow", message: kept)])
    }
}
