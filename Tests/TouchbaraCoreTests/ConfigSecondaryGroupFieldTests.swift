import Foundation
import Testing

@testable import TouchbaraCore

/// The `bar.secondaryGroup` field: the Secondary Group that Settings keeps while Default Group is a group. It is
/// written only when it is set, read with the form check that `bar.mainView` uses, warned about when its value is
/// not a group id, kept with no warning when it is absent or null, and written back by a save while app views take
/// over the bar. The bar's own main view never reads it.
@Suite("Config bar field secondaryGroup: written, read and kept")
struct ConfigSecondaryGroupFieldTests {
    /// The Secondary Group every test below sets.
    private static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// The `bar` object the writer writes for `document`, read without the reader, so a test reads the bytes
    /// the writer gave rather than what a read gives back.
    private func barObject(_ document: ConfigDocument) throws -> [String: Any] {
        let data = try document.encoded()
        let file = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(file["bar"] as? [String: Any])
    }

    /// Input: a document whose secondaryGroup is media-keys, written and read again, once with app views taking
    /// over the bar (the default) and once without. Expected: media-keys comes back with no warning in both cases.
    /// Why: the field is a group id in `bar`, so a save writes it and the reader reads it back, and a value left
    /// over while app views take over is kept like any other until the next Default Group write.
    @Test("secondaryGroup round-trips, with app views taking over the bar or not")
    func secondaryGroupRoundTrips() throws {
        for takeOver in [true, false] {
            let document = ConfigDocument(
                groups: PrebuiltGroups.all, secondaryGroup: Self.mediaKeys, appViewsTakeOver: takeOver)
            let parsed = try #require(WarningFixtures.parsedFile(try document.encoded()))
            #expect(parsed.config.secondaryGroup == Self.mediaKeys, "take-over \(takeOver)")
            #expect(parsed.warnings.isEmpty, "take-over \(takeOver)")
        }
    }

    /// Input: the default document, and the same document with secondaryGroup media-keys. Expected: the default
    /// writes only height in `bar`, and the other writes secondaryGroup beside it as the text media-keys. Why: the
    /// field is written only when it is set, so a file that never chose a Secondary Group keeps the bytes it has.
    @Test("secondaryGroup is written only when it is set, as text")
    func secondaryGroupIsWrittenOnlyWhenSet() throws {
        let unset = try barObject(ConfigDocument(groups: PrebuiltGroups.all))
        #expect(Set(unset.keys) == ["height"])
        let set = try barObject(ConfigDocument(groups: PrebuiltGroups.all, secondaryGroup: Self.mediaKeys))
        #expect(Set(set.keys) == ["height", "secondaryGroup"])
        #expect(set["secondaryGroup"] as? String == "media-keys")
    }

    /// Input: a file whose `bar` has no secondaryGroup key, and the same file with the key set to null. Expected:
    /// each reads with no Secondary Group, no warning and no kept key. Why: an absent or null value means no saved
    /// Secondary Group, as an absent or null mainView does, and a key this version uses is never kept.
    @Test("an absent or null secondaryGroup takes none, with no warning and no kept key")
    func absentOrNullSecondaryGroupTakesNone() throws {
        let files = [#"{"version":2,"bar":{"height":40}}"#, #"{"version":2,"bar":{"secondaryGroup":null}}"#]
        for json in files {
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.secondaryGroup == nil, "\(json)")
            #expect(parsed.warnings.isEmpty, "\(json)")
            #expect(parsed.config.kept.bar.isEmpty, "\(json)")
        }
    }

    /// Input: secondaryGroup set to 5, to "Not An Id", to empty text and to true. Expected: each file reads with no
    /// Secondary Group, one warning names bar.secondaryGroup and says what this run uses, and nothing is kept. Why:
    /// the field holds a group id, so any other value is a bad scalar that takes the default and warns,
    /// as bar.mainView does.
    @Test("a wrong secondaryGroup warns and takes none")
    func wrongSecondaryGroupWarnsAndTakesNone() throws {
        for value in ["5", "\"Not An Id\"", "\"\"", "true"] {
            let json = #"{"version":2,"bar":{"secondaryGroup":\#(value)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.secondaryGroup == nil, "\(value)")
            #expect(parsed.warnings.map(\.field) == ["bar.secondaryGroup"], "\(value)")
            let message = try #require(parsed.warnings.first?.message)
            #expect(message.contains("This run uses"), "\(value)")
            #expect(parsed.config.kept.bar.isEmpty, "\(value)")
        }
    }

    /// Input: a document with mainView unset and no Secondary Group, and the same document with secondaryGroup
    /// media-keys, each with app views taking over the bar and each without. Expected: `MainView.resolve` gives the
    /// same main view for each pair, the first group, with an app in front and without one. Why: the bar never
    /// reads secondaryGroup. Settings reads it only to restore the choice when App Group comes back, so a value
    /// left over here changes nothing the bar shows.
    @Test("the bar's main view never reads secondaryGroup")
    func theBarsMainViewNeverReadsSecondaryGroup() {
        let front = "com.example.app"
        for takeOver in [true, false] {
            let without = ConfigDocument(groups: PrebuiltGroups.all, appViewsTakeOver: takeOver)
            var stray = without
            stray.secondaryGroup = Self.mediaKeys
            #expect(MainView.resolve(in: stray) == MainView.resolve(in: without), "take-over \(takeOver)")
            #expect(MainView.resolve(in: stray) == PrebuiltGroups.functionKeys.id, "take-over \(takeOver)")
            #expect(
                MainView.resolve(in: stray, frontBundleID: front, app: nil)
                    == MainView.resolve(in: without, frontBundleID: front, app: nil),
                "take-over \(takeOver), an app in front")
        }
    }
}
