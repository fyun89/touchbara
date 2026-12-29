import Testing

@testable import TouchbaraCore

@Suite("Preset icon search")
struct PresetIconSearchTests {
    /// Input: the empty query. Expected: every category in order, holding every icon. Why: an empty search shows the
    /// whole popover, with its headings.
    @Test("an empty search shows every icon in every category")
    func emptySearchShowsEverything() {
        let sections = PresetIcons.sections(matching: "")
        #expect(sections.map(\.category) == PresetIconCategory.allCases)
        #expect(sections.flatMap(\.icons) == PresetIcons.all)
    }

    /// Input: a query of spaces only, and the empty query. Expected: the same sections. Why: the text is trimmed, so a
    /// blank search is an empty search.
    @Test("a query of spaces only is the same as an empty search")
    func blankSearchIsEmpty() {
        #expect(PresetIcons.sections(matching: "   ") == PresetIcons.sections(matching: ""))
    }

    /// Input: `CLO` and `clo`. Expected: the same icons, and the clock among them. Why: case is ignored.
    @Test("a search ignores case")
    func searchIgnoresCase() {
        let lower = symbols(matching: "clo")
        #expect(symbols(matching: "CLO") == lower)
        #expect(lower.contains("clock"))
    }

    /// Input: `café` with its accent, and `cafe` without it. Expected: the coffee icon for both. Why: diacritics are
    /// ignored.
    @Test("a search ignores diacritics")
    func searchIgnoresDiacritics() {
        #expect(symbols(matching: "café").contains("cup.and.saucer"))
        #expect(symbols(matching: "cafe").contains("cup.and.saucer"))
    }

    /// Input: `clo`, the start of the Clock's name. Expected: the clock and the close cross (its name starts with
    /// `clo`), but not the star. Why: a search matches part of a name, so a typed prefix finds the icon.
    @Test("a partial word finds every icon whose name or words contain it")
    func partialWordMatches() {
        let found = symbols(matching: "clo")
        #expect(found.contains("clock"))
        #expect(found.contains("xmark"))
        #expect(!found.contains("star"))
    }

    /// Input: `bookmark`, a search word of the star only. Expected: the star. Why: a search matches the search words
    /// as well as the readable name.
    @Test("a search finds an icon by one of its search words")
    func searchFindsBySearchWord() {
        #expect(symbols(matching: "bookmark") == ["star"])
    }

    /// Input: `thumbs up`, the readable name of the thumbs up icon. Expected: that icon alone. Why: the readable name
    /// is searched, and every typed word must match, so the arrows named `Up` drop out.
    @Test("a search finds an icon by its readable name, every word must match")
    func searchFindsByReadableName() {
        #expect(symbols(matching: "thumbs up") == ["hand.thumbsup"])
    }

    /// Input: `star favorite` (both words of the star), `  favorite   star ` (extra spaces, other order) and
    /// `star zebra` (a word nothing holds). Expected: the star for the first two, nothing for the third. Why: every
    /// typed word must match, in any order, with the spaces trimmed.
    @Test("every typed word must match, in any order, with spaces trimmed")
    func everyWordMustMatch() {
        #expect(symbols(matching: "star favorite") == ["star"])
        #expect(symbols(matching: "  favorite   star ") == ["star"])
        #expect(symbols(matching: "star zebra").isEmpty)
    }

    /// Input: `zzzz`, which no icon holds. Expected: no sections at all. Why: a search with no match shows no headings,
    /// and the popover shows its no-match note instead.
    @Test("a search with no match gives no sections")
    func noMatchGivesNoSections() {
        #expect(PresetIcons.sections(matching: "zzzz").isEmpty)
    }

    /// Input: `bookmark`, which only General holds. Expected: one section, General. Why: a category with no match is
    /// left out, not shown empty.
    @Test("a category with no match is left out of the sections")
    func categoriesWithoutAMatchAreHidden() {
        #expect(PresetIcons.sections(matching: "bookmark").map(\.category) == [.general])
    }

    /// Input: the query for the Desk clock, `desk`. Expected: the desk clock and the desktop computer, each by its
    /// readable name, in the order of the list. Why: names as well as words are searched, and the order of the list is
    /// the order of the popover.
    @Test("a search keeps the order of the list")
    func searchKeepsTheListOrder() {
        #expect(symbols(matching: "desk") == ["deskclock", "desktopcomputer"])
    }

    /// Input: the query `wireless`, which the Wireless icon (Web and talk) and the Bluetooth icon (Devices) hold.
    /// Expected: two sections, Web and talk then Devices, and each holds only icons of its own category. Why: a section
    /// lists only the icons under its heading.
    @Test("each section holds only the icons of its own category")
    func sectionsHoldTheirOwnCategory() {
        let sections = PresetIcons.sections(matching: "wireless")
        #expect(sections.map(\.category) == [.webAndTalk, .devices])
        for section in sections {
            #expect(section.icons.allSatisfy { $0.category == section.category })
        }
    }

    /// The symbol names of the icons a search finds, in the order the sections show them.
    private func symbols(matching query: String) -> [String] {
        PresetIcons.sections(matching: query).flatMap(\.icons).map(\.symbol)
    }
}
