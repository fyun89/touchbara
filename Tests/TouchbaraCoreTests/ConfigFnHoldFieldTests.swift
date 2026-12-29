import Foundation
import Testing

@testable import TouchbaraCore

/// The `bar.fnHold` field: the choice that holding fn shows. It is written only when it is not Function Keys, read
/// with the form checks of the other group fields, warned about when its value is neither a group id nor nextGroup,
/// and kept with no warning when it is absent or null. The bar reads the choice through `FnHoldChoice.effective`.
@Suite("Config bar field fnHold: written, read and kept")
struct ConfigFnHoldFieldTests {
    /// The group the tests below choose.
    private static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// The `bar` object the writer writes for `document`, read without the reader, so a test reads the bytes the
    /// writer gave rather than what a read gives back.
    private func barObject(_ document: ConfigDocument) throws -> [String: Any] {
        let data = try document.encoded()
        let file = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(file["bar"] as? [String: Any])
    }

    /// Input: a document whose fnHold is media-keys, and one whose fnHold is nextGroup, each written and read again.
    /// Expected: each comes back with no warning and as the same choice. Why: the field is a choice in `bar`, so a
    /// save writes it and the reader reads it back.
    @Test("fnHold round-trips as a group and as the next group")
    func fnHoldRoundTrips() throws {
        for choice in [FnHoldChoice.group(Self.mediaKeys), .nextGroup] {
            let document = ConfigDocument(groups: PrebuiltGroups.all, fnHold: choice)
            let parsed = try #require(WarningFixtures.parsedFile(try document.encoded()))
            #expect(parsed.config.fnHold == choice, "\(choice)")
            #expect(parsed.warnings.isEmpty, "\(choice)")
        }
    }

    /// Input: the default document, the same document with fnHold set to Function Keys, and the same document with
    /// fnHold set to media-keys and then to nextGroup. Expected: the first two write only height in `bar`, media-keys
    /// writes the text media-keys and nextGroup writes the text nextGroup. Why: the field is written only when it is
    /// not the default, so a file that keeps the default keeps the bytes it has today.
    @Test("fnHold is written only when it is not Function Keys, as its file text")
    func fnHoldIsWrittenOnlyWhenItIsNotTheDefault() throws {
        let unset = try barObject(ConfigDocument(groups: PrebuiltGroups.all))
        #expect(Set(unset.keys) == ["height"])
        let functionKeys = ConfigDocument(groups: PrebuiltGroups.all, fnHold: ConfigDocument.defaultFnHold)
        #expect(Set(try barObject(functionKeys).keys) == ["height"])
        let media = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(Self.mediaKeys))
        #expect(try barObject(media)["fnHold"] as? String == "media-keys")
        let next = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .nextGroup)
        #expect(try barObject(next)["fnHold"] as? String == "nextGroup")
    }

    /// Input: a file whose bar has no fnHold key, and the same file with the key set to null. Expected: each reads as
    /// Function Keys, with no warning and no kept key. Why: an absent or null value means the default, as it does for
    /// the other bar fields, and a key this version uses is never kept.
    @Test("an absent or null fnHold reads as Function Keys, with no warning and no kept key")
    func absentOrNullFnHoldIsFunctionKeys() throws {
        #expect(ConfigDocument.defaultFnHold == .group(PrebuiltGroups.functionKeys.id), "the default")
        let files = [#"{"version":2,"bar":{"height":40}}"#, #"{"version":2,"bar":{"fnHold":null}}"#]
        for json in files {
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.fnHold == ConfigDocument.defaultFnHold, "\(json)")
            #expect(parsed.warnings.isEmpty, "\(json)")
            #expect(parsed.config.kept.bar.isEmpty, "\(json)")
        }
    }

    /// Input: a file whose fnHold is the group id media-keys, and one whose fnHold is the word nextGroup. Expected:
    /// each reads as the choice its text names, with no warning and no kept key. Why: a group id and the word nextGroup
    /// are the two values the file allows, and both are known fields rather than unknown keys.
    @Test("a group id and nextGroup are read as the choice they name")
    func aGroupIdAndNextGroupAreRead() throws {
        let group = try #require(WarningFixtures.parsed(#"{"version":2,"bar":{"fnHold":"media-keys"}}"#))
        #expect(group.config.fnHold == .group(Self.mediaKeys))
        #expect(group.warnings.isEmpty)
        let next = try #require(WarningFixtures.parsed(#"{"version":2,"bar":{"fnHold":"nextGroup"}}"#))
        #expect(next.config.fnHold == .nextGroup)
        #expect(next.warnings.isEmpty)
        #expect(next.config.kept.bar.isEmpty)
    }

    /// Input: fnHold set to 5, to "Not An Id", to "NextGroup" (the wrong spelling), to empty text and to true.
    /// Expected: each file reads as Function Keys, one warning names bar.fnHold and says what this run uses, and
    /// nothing is kept. Why: the field holds a group id or nextGroup, so any other value is a bad scalar that takes
    /// the default and warns, as bar.secondaryGroup does.
    @Test("a wrong fnHold warns and reads as Function Keys")
    func aWrongFnHoldWarnsAndReadsAsFunctionKeys() throws {
        for value in ["5", "\"Not An Id\"", "\"NextGroup\"", "\"\"", "true"] {
            let json = #"{"version":2,"bar":{"fnHold":\#(value)}}"#
            let parsed = try #require(WarningFixtures.parsed(json))
            #expect(parsed.config.fnHold == ConfigDocument.defaultFnHold, "\(value)")
            #expect(parsed.warnings.map(\.field) == ["bar.fnHold"], "\(value)")
            let message = try #require(parsed.warnings.first?.message)
            let shown = "This run uses Function Keys if the file has it, else the next group."
            #expect(message.contains(shown), "\(value)")
            #expect(parsed.config.kept.bar.isEmpty, "\(value)")
        }
    }
}
