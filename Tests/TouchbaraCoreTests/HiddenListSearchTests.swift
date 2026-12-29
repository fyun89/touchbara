import Testing

@testable import TouchbaraCore

/// The search box of the Hidden list. The query is trimmed, every word typed has to appear in a row's title
/// or its detail, case and diacritics do not count, and a heading with no matching row is dropped.
@Suite("Hidden list search")
struct HiddenListSearchTests {
    /// Input: the default list searched with "" and then with "   " (three spaces). Expected: every row is drawn
    /// in both cases, and the no-match state is off. Why: an empty query, or one that is only spaces once trimmed,
    /// shows everything.
    @Test("an empty or blank query shows every row")
    func blankQueryShowsEverything() throws {
        let everything = try HiddenFixtures.list().rows.map(\.id)
        for query in ["", "   "] {
            let hidden = try HiddenFixtures.list(query: query)
            #expect(hidden.rows.map(\.id) == everything)
            #expect(hidden.showsNoMatch == false)
        }
    }

    /// Input: the default list searched for "always". Expected: the three spacers, in their order, under Spacers
    /// only. Why: a spacer's detail reads "Always", so a search finds a row by what it says, not only by its title.
    @Test("a search finds a row by its detail, not only its title")
    func searchReadsTheDetail() throws {
        let hidden = try HiddenFixtures.list(query: "always")
        #expect(hidden.rows.map(\.id) == SpacerVariant.allCases.map(\.id))
        #expect(hidden.sections.map(\.section) == [.spacers])
    }

    /// Input: the default list searched for "slider", which only the volume control's detail says. Expected: the
    /// volume control alone, under Keyboard. Why: a built-in control is searched by its kind as well as its title.
    @Test("a built-in control is found by its kind")
    func builtInControlIsFoundByKind() throws {
        let hidden = try HiddenFixtures.list(query: "slider")
        #expect(hidden.rows.map(\.id) == ["volume"])
        #expect(hidden.sections.map(\.section) == [.keyboard])
    }

    /// Input: the default list searched for "calculator", the full name of the built-in Calc. Expected: the Calc
    /// row alone, found through its detail "Opens Calculator". Why: the built-in is
    /// titled "Calc" but its detail names the app, so a search for the full name must find it.
    @Test("searching the full app name finds the built-in Calc through its detail")
    func fullAppNameFindsCalc() throws {
        let hidden = try HiddenFixtures.list(query: "calculator")
        #expect(hidden.rows.map(\.id) == ["calculator"])
    }

    /// Input: the default list searched for "calc opens". Expected: the Calc row, since "calc" is in its title and
    /// "opens" in its detail. Why: each word typed has to appear in the title or the detail of the row, and the two
    /// words may come from different fields.
    @Test("each word is matched in the title or the detail, so two words may come from different fields")
    func wordsMayComeFromDifferentFields() throws {
        let hidden = try HiddenFixtures.list(query: "calc opens")
        #expect(hidden.rows.map(\.id) == ["calculator"])
    }

    /// Input: the default list searched for "calc zzz", where no row holds "zzz". Expected: no rows and the
    /// no-match state. Why: every word has to match, so one word that no row holds leaves every row out.
    @Test("every word has to match, so one word no row holds leaves every row out")
    func oneUnmatchedWordLeavesEveryRowOut() throws {
        let hidden = try HiddenFixtures.list(query: "calc zzz")
        #expect(hidden.rows.isEmpty)
        #expect(hidden.showsNoMatch)
    }

    /// Input: an unused app button titled "Ärger" and the queries "ARGER", "arger" and "Ärger". Expected: each one
    /// finds that row alone. Why: the match ignores case and diacritics in both directions, so a plain search finds
    /// an accented title and an accented search finds a plain one.
    @Test("a search ignores case and diacritics")
    func caseAndDiacriticsAreIgnored() throws {
        let unused = [HiddenFixtures.appItem("button-arger", title: "Ärger", path: "/Applications/Ärger.app")]
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, unused: unused)
        for query in ["ARGER", "arger", "Ärger"] {
            let hidden = try HiddenFixtures.list(config, query: query)
            #expect(hidden.rows.map(\.id) == ["button-arger"])
        }
    }

    /// Input: the default list searched for "safari", which only the built-in Safari row holds. Expected: the Apps
    /// heading alone, with the Safari row. Why: a heading with no matching row is not drawn.
    @Test("a heading with no matching row is not drawn")
    func headingWithoutAMatchIsDropped() throws {
        let hidden = try HiddenFixtures.list(query: "safari")
        #expect(hidden.sections.map(\.section) == [.apps])
        #expect(hidden.rows.map(\.id) == ["safari"])
    }

    /// Input: the default list searched for "zzzz", which no row holds. Expected: no sections, no rows, and the
    /// no-match state on. Why: no rows gives the no-match state, which the list draws as its one row.
    @Test("a query no row matches gives no rows and the no-match state")
    func noMatchGivesTheNoMatchState() throws {
        let hidden = try HiddenFixtures.list(query: "zzzz")
        #expect(hidden.sections.isEmpty)
        #expect(hidden.rows.isEmpty)
        #expect(hidden.showsNoMatch)
    }

    /// Input: a Google Chrome button already on the shown group, Chrome installed, and the search "chrome".
    /// Expected: no rows and the no-match state. The installed row is left out because the shown group opens
    /// Chrome, and no built-in holds the word, so a search for an app on the bar finds nothing.
    @Test("a search for an app already on the shown group finds nothing")
    func searchForAShownAppFindsNothing() throws {
        let shownButton = HiddenFixtures.appItem(
            "button-chrome", title: "Google Chrome", path: "/Applications/Google Chrome.app")
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items + [shownButton])
        let chrome = HiddenFixtures.app(
            "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")
        let hidden = try HiddenFixtures.list(config, installed: [chrome], query: "chrome")
        #expect(hidden.rows.isEmpty)
        #expect(hidden.showsNoMatch)
    }

    /// Input: installed apps Google Chrome and Slack, searched for "google chr". Expected: the Chrome row alone.
    /// Why: a typed word is matched anywhere in a title, so "chr" finds the part of "Chrome".
    @Test("a typed word may be part of a longer word of the title")
    func partialWordsMatch() throws {
        let chrome = HiddenFixtures.app(
            "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")
        let slack = HiddenFixtures.app(
            "Slack", at: "/Applications/Slack.app", bundle: "com.tinyspeck.slackmacgap")
        let hidden = try HiddenFixtures.list(installed: [chrome, slack], query: "google chr")
        #expect(hidden.rows.map(\.id) == ["installed:com.google.Chrome"])
    }
}
