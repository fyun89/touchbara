import Testing

@testable import TouchbaraCore

/// A button of five grid units with a symbol, its title and the preset help `help`, where "" is no help.
private func button(_ id: String, title: String, help: String) -> AppPresetButton {
    let item = BarItem(
        id: id, kind: .button(.mediaKey(.previous)), title: title, symbol: "chevron.backward",
        width: .fixed(WidthUnits.width(units: 5)))
    return AppPresetButton(item: item, help: help)
}

/// A preset of a button with no preset help, a spacer and a button with "Next tab" as its help. At 350 points it is
/// compact: the full row needs 462 points and the compact row 330.
private func untitledHelpPreset() -> AppPreset {
    let gap = AppPresetButton(item: BarItem(id: "gap", kind: .spacer), help: "")
    return AppPreset(
        bundleID: "test.untitled", name: "Untitled",
        buttons: [
            button("prev", title: "Prev Tab", help: ""), gap,
            button("next", title: "Next Tab", help: "Next tab")
        ])
}

/// What an app view draws at one width and page: the items of the page, and the words and kept titles its buttons read.
@Suite("The content an app view draws")
struct AppViewContentTests {
    // Input: Chrome's app view at 1470 points, where the full row fits. Expected: the items are the preset's items as
    // they are, and each button reads its preset help, with no kept titles. Why: a view that fits shows its buttons
    // whole, with their titles, and the words of the preset are their tooltips and names.
    @Test("a view that fits the width shows its items as they are, with the preset help of each button")
    func aViewThatFitsTheWidthShowsItsItemsAsTheyAre() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let content = AppViewContent(preset: chrome, width: 1470, page: 0)
        #expect(content.items == chrome.items)
        #expect(content.help == chrome.help)
        #expect(content.keptTitles == chrome.keptTitles)
    }

    // Input: Chrome's app view at 1280 points, where the full row (1342 points) does not fit and the compact row
    // (726 points) does. Expected: every button is compact with no title, and one page with no More. Each button
    // reads its preset help, which is its name now that its title is gone. Why: compact buttons show their symbol
    // alone, so the words must come from the preset.
    @Test("a compact view names each button by its preset help, and shows no More for one page")
    func aCompactViewNamesEachButtonByItsPresetHelp() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let content = AppViewContent(preset: chrome, width: 1280, page: 0)
        #expect(content.items.allSatisfy { $0.title.isEmpty }, "compact buttons show their symbol alone")
        #expect(content.help == chrome.help, "every button reads its preset help, and no spacer has a word")
        #expect(!content.items.contains { $0.id == AppViewFit.moreID }, "one page has no More")
    }

    // Input: a compact view of a button titled "Prev Tab" with no preset help, a spacer, and a button titled "Next
    // Tab" with "Next tab" as its help. Expected: the first button reads "Prev Tab", its full title, the second
    // reads "Next tab", and the spacer reads nothing. Why: a compact button with no help must not be blank or named
    // by its raw id, so its full title stands in for the help the compact row cut away.
    @Test("a compact button with no preset help is named by its full title")
    func aCompactButtonWithNoPresetHelpIsNamedByItsFullTitle() {
        let content = AppViewContent(preset: untitledHelpPreset(), width: 350, page: 0)
        #expect(content.items.allSatisfy { $0.title.isEmpty }, "the compact row shows the symbols alone")
        #expect(content.help["prev"] == "Prev Tab", "the untitled help is the full title")
        #expect(content.help["next"] == "Next tab", "a preset help wins over the full title")
        #expect(content.help["gap"] == nil, "a spacer has no word")
    }

    // Input: Herdr's app view at 1280 points, with its typing buttons, which keep their titles in a compact view.
    // Expected: the kept titles are Herdr's, and each kept button keeps its title. Why: a typing button names the word
    // it types, so the compact row must not cut that word away.
    @Test("a compact view keeps the title of each typing button")
    func aCompactViewKeepsTheTitleOfEachTypingButton() throws {
        let herdr = try BarViewsFixtures.preset(BarViewsFixtures.herdrID)
        let content = AppViewContent(preset: herdr, width: 1280, page: 0)
        #expect(!herdr.keptTitles.isEmpty, "Herdr has typing buttons to keep")
        #expect(content.keptTitles == herdr.keptTitles)
        let originalTitles = Dictionary(uniqueKeysWithValues: herdr.items.map { ($0.id, $0.title) })
        for item in content.items where content.keptTitles.contains(item.id) {
            #expect(item.title == originalTitles[item.id], "a kept button keeps its title")
        }
    }

    // Input: Chrome's app view at 400 points, where the compact row is cut into pages. Expected: the page ends with
    // the More, which has no word of its own here, and the words are the preset help of the buttons on the page only.
    // Why: the More names itself by its title, and a button of another page is not on the bar, so it needs no word.
    @Test("a paged view ends its page with the More and reads the help of the buttons on that page")
    func aPagedViewEndsItsPageWithTheMoreAndReadsTheHelpOfItsButtons() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let content = AppViewContent(preset: chrome, width: 400, page: 0)
        #expect(content.items.last?.id == AppViewFit.moreID, "a paged view ends its page with the More")
        let shownIDs = Set(content.items.map(\.id))
        #expect(
            content.help == chrome.help.filter { shownIDs.contains($0.key) },
            "only the page's buttons have words")
        let nextPage = AppViewContent(preset: chrome, width: 400, page: 1)
        #expect(nextPage.items.map(\.id) != content.items.map(\.id), "the next page shows other buttons")
    }

    // Input: Chrome's app view at 400 points, turned past its last page, so the page count wraps the page to the
    // first one. Expected: the same content as the first page. Why: a page past the last one is the first, as
    // `AppViewFit` says, and the content follows that rule rather than making its own.
    @Test("a page past the last one shows the first page")
    func aPagePastTheLastOneShowsTheFirstPage() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let pageCount = AppViewFit.fit(chrome.items, keptTitles: chrome.keptTitles, width: 400, page: 0)
            .pageCount
        #expect(pageCount > 1, "the view is paged at 400 points")
        #expect(
            AppViewContent(preset: chrome, width: 400, page: pageCount)
                == AppViewContent(preset: chrome, width: 400, page: 0))
    }
}
