import Foundation
import Testing

@testable import TouchbaraCore

/// The writer writes the kept keys and the integrations members back, so a save never drops what
/// this version does not use.
@Suite("Config file writer: kept keys and integrations are written back (version 2)")
struct ConfigKeptKeysWriterTests {
    /// A document with one kept key at each of the three levels.
    static let documentWithKeptKeys = ConfigDocument(
        groups: PrebuiltGroups.all,
        kept: KeptKeys(
            topLevel: ["note": .string("hello")],
            bar: ["shadow": .number(1)],
            appearance: ["shadow": .bool(true)]))

    /// The bytes of `data` as a JSON object, read without the reader, so that a test checks the
    /// bytes themselves.
    private func object(_ data: Data) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    /// Input: the document with a kept key at the top level, in bar and in appearance. Expected:
    /// the bytes hold each key with its value, at its own level. Why: the next save writes back
    /// what was read.
    @Test("kept keys at the top level, bar and appearance are written back as they were read")
    func keptKeysAreWritten() throws {
        let json = try object(Self.documentWithKeptKeys.encoded())
        #expect(json["note"] as? String == "hello")
        let bar = try #require(json["bar"] as? [String: Any])
        #expect(bar["shadow"] as? Int == 1)
        let appearance = try #require(json["appearance"] as? [String: Any])
        #expect(appearance["shadow"] as? Bool == true)
    }

    /// Input: the document with kept keys, written and read again. Expected: the same document,
    /// and the reader names each kept key. Why: a kept key survives a round trip, and it is named
    /// again on each launch until it is removed.
    @Test("a document with kept keys reads back equal, and the reader names each kept key")
    func keptKeysSurviveAWriteAndARead() throws {
        let data = try Self.documentWithKeptKeys.encoded()
        let parsed = try #require(WarningFixtures.parsedFile(data))
        #expect(parsed.config == Self.documentWithKeptKeys)
        let fields = WarningFixtures.sortedFields(parsed.warnings)
        #expect(fields == ["appearance.shadow", "bar.shadow", "note"])
    }

    /// Input: the document with kept keys, and copies that change one kept key each. Expected: no
    /// copy is equal to the document. Why: equality includes the kept keys, so a change to them is
    /// seen as a change to the document.
    @Test("documents that differ only in a kept key are not equal")
    func keptKeysTakePartInEquality() {
        let plain = ConfigDocument(groups: PrebuiltGroups.all)
        #expect(Self.documentWithKeptKeys != plain)
        let copies = [
            KeptKeys(
                topLevel: ["note": .string("bye")], bar: ["shadow": .number(1)],
                appearance: ["shadow": .bool(true)]),
            KeptKeys(
                topLevel: ["note": .string("hello")], bar: ["shadow": .number(2)],
                appearance: ["shadow": .bool(true)]),
            KeptKeys(
                topLevel: ["note": .string("hello")], bar: ["shadow": .number(1)],
                appearance: ["shadow": .bool(false)])
        ]
        for kept in copies {
            let copy = ConfigDocument(groups: PrebuiltGroups.all, kept: kept)
            #expect(copy != Self.documentWithKeptKeys)
        }
    }

    /// Input: integrations with one member, written and read again. Expected: the member is in the
    /// bytes and comes back equal, with no warning. Why: integrations is a reserved object, so no save may
    /// drop its members.
    @Test("integrations members are written and read back with no warning")
    func integrationsMembersSurvive() throws {
        let document = ConfigDocument(groups: PrebuiltGroups.all, integrations: ["token": .string("abc")])
        let data = try document.encoded()
        let json = try object(data)
        let integrations = try #require(json["integrations"] as? [String: Any])
        #expect(integrations["token"] as? String == "abc")
        let parsed = try #require(WarningFixtures.parsedFile(data))
        #expect(parsed.config.integrations == ["token": .string("abc")])
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: a document whose classic and glass settings each have one kept key. Expected: the
    /// bytes hold each key inside its own section, and the document reads back equal. Why: the
    /// classic and glass settings keep their unknown keys, so the next save writes them back there.
    @Test("kept keys inside the classic and glass settings are written back inside those sections")
    func classicAndGlassKeysAreWritten() throws {
        let kept = KeptKeys(classic: ["shadow": .number(1)], glass: ["x": .string("y")])
        let document = ConfigDocument(groups: PrebuiltGroups.all, kept: kept)
        let data = try document.encoded()
        let json = try object(data)
        let appearance = try #require(json["appearance"] as? [String: Any])
        let classic = try #require(appearance["classic"] as? [String: Any])
        #expect(classic["shadow"] as? Int == 1)
        let glass = try #require(appearance["glass"] as? [String: Any])
        #expect(glass["x"] as? String == "y")
        let parsed = try #require(WarningFixtures.parsedFile(data))
        #expect(parsed.config == document)
    }
}
