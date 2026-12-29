import Testing

@testable import TouchbaraCore

/// What Return in the Hidden search box does: it places the selected match the way Show does, and it never
/// presses Save. The rule answers with the id to show, or with nothing, so it cannot save.
@Suite("Return in the Hidden search box")
struct HiddenReturnTests {
    /// Input: the query "chr", the Chrome row selected among the matches. Expected: show the Chrome row. Why:
    /// the selected match is the row Return places.
    @Test("Return places the selected match")
    func returnPlacesTheSelectedMatch() throws {
        let rows = try chromeSearch(query: "chr")
        #expect(
            HiddenReturn.answer(query: "chr", selected: "installed:com.google.Chrome", rows: rows)
                == .show(id: "installed:com.google.Chrome"))
    }

    /// Input: the query "chr" with no row selected, and the one Chrome match. Expected: show the first match.
    /// Why: while the box holds text the first match is the selected one, so Return acts on it even when the
    /// selection was lost.
    @Test("with no row selected Return places the first match")
    func returnPlacesTheFirstMatchWhenNothingIsSelected() throws {
        let rows = try chromeSearch(query: "chr")
        #expect(
            HiddenReturn.answer(query: "chr", selected: nil, rows: rows)
                == .show(id: "installed:com.google.Chrome"))
    }

    /// Input: the query "chr" with the Calc row selected, which the search has filtered out, so only Chrome draws.
    /// Expected: show Chrome. Why: a selection the search no longer draws is not a match, so the first match is used.
    @Test("a selection the search has filtered out is replaced by the first match")
    func returnIgnoresAFilteredOutSelection() throws {
        let rows = try chromeSearch(query: "chr")
        #expect(
            HiddenReturn.answer(query: "chr", selected: "calculator", rows: rows)
                == .show(id: "installed:com.google.Chrome"))
    }

    /// Input: the query "zzz", which no row holds, so the list is empty. Expected: nothing happens. Why: with
    /// no match there is no row to place, and Return never saves.
    @Test("Return with no match does nothing")
    func returnWithNoMatchDoesNothing() throws {
        let rows = try chromeSearch(query: "zzz")
        #expect(HiddenReturn.answer(query: "zzz", selected: nil, rows: rows) == .nothing)
    }

    /// Input: a blank query, "   ", with the Safari row selected and every row drawn. Expected: nothing happens.
    /// Why: with no text in the box there is no match to place, so Return does nothing even with a row selected.
    @Test("Return with a blank query does nothing, even with a row selected")
    func returnWithABlankQueryDoesNothing() throws {
        let rows = try chromeSearch(query: "   ")
        #expect(HiddenReturn.answer(query: "   ", selected: "safari", rows: rows) == .nothing)
    }

    /// The entry rows of the default config with one installed app, Google Chrome, searched for `query`. The search
    /// for "chr" finds Chrome through its title and no other row.
    private func chromeSearch(query: String) throws -> [HiddenRow] {
        let chrome = HiddenFixtures.app(
            "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")
        return try HiddenFixtures.list(installed: [chrome], query: query).rows
    }
}
