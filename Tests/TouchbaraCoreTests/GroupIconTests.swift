import Testing

@testable import TouchbaraCore

/// The SF Symbol names the bar tries for a group's icon, best first.
@Suite("Group icon names to try")
struct GroupIconTests {
    /// Input: the symbol "". Expected: only `["square.grid.2x2"]`. Why: a group with no icon of its own is
    /// drawn with the default icon, and there is no first name to try in front of it.
    @Test("an empty symbol gives only the default icon")
    func emptySymbolGivesDefaultOnly() {
        #expect(GroupIcon.candidates(for: "") == [BarGroup.defaultSymbol])
    }

    /// Input: a symbol of three spaces. Expected: only the default icon. Why: blank text carries no name, so
    /// trying it would ask the system for nothing and waste the turn before the default.
    @Test("a symbol of only spaces gives only the default icon")
    func spacesOnlyGivesDefaultOnly() {
        #expect(GroupIcon.candidates(for: "   ") == [BarGroup.defaultSymbol])
    }

    /// Input: the symbol "music.note", which is not the default. Expected: `["music.note",
    /// "square.grid.2x2"]`. Why: the group's own name comes first, and the default icon is behind it for a
    /// name the system does not know.
    @Test("a normal symbol is tried first and the default icon is the fallback")
    func normalSymbolComesFirstWithDefaultAfter() {
        #expect(GroupIcon.candidates(for: "music.note") == ["music.note", BarGroup.defaultSymbol])
    }

    /// Input: the symbol "square.grid.2x2", the default itself. Expected: that name once. Why: the app
    /// would try the same name twice, so the list gives it once.
    @Test("a symbol that is the default icon is given once")
    func defaultSymbolIsGivenOnce() {
        #expect(GroupIcon.candidates(for: BarGroup.defaultSymbol) == [BarGroup.defaultSymbol])
    }

    /// Input: the symbol "music.note" with two spaces on each side. Expected: that name and the default,
    /// in that order. Why: a stored file can hold spaces around the name, and a name with spaces in it is no
    /// SF Symbol the system knows.
    @Test("a symbol with spaces around it is trimmed before it is tried")
    func surroundingSpacesAreTrimmed() {
        #expect(GroupIcon.candidates(for: "  music.note  ") == ["music.note", BarGroup.defaultSymbol])
    }

    /// Input: the default icon with a space in front and behind. Expected: the default icon once. Why:
    /// trimming can turn a name into the default, and then the list must not repeat it.
    @Test("a padded default symbol is trimmed to the default and given once")
    func paddedDefaultSymbolIsTrimmedToTheDefault() {
        #expect(GroupIcon.candidates(for: " \(BarGroup.defaultSymbol) ") == [BarGroup.defaultSymbol])
    }

    /// Input: a symbol the system does not know, "made.up.icon". Expected: that name first and the default
    /// second. Why: Core cannot tell which names exist; the fallback is what makes an unknown name
    /// harmless.
    @Test("an unknown symbol is still tried first with the default behind it")
    func unknownSymbolKeepsDefaultAsFallback() {
        #expect(GroupIcon.candidates(for: "made.up.icon") == ["made.up.icon", BarGroup.defaultSymbol])
    }
}
