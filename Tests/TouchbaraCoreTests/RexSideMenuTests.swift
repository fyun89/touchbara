import Testing

@testable import TouchbaraCore

/// The Rex side menu button: a press button that opens or closes Rex's side menu with Command+/. The Rex preset
/// holds it right after Sessions, and the Rex app view at the standard bar width keeps every label on one page.
@Suite("The Rex side menu button")
struct RexSideMenuTests {
    // Input: the Rex preset and its entry with the item id `app.rex.side-menu`. Expected: a press button titled
    // "Side Menu" with the symbol `sidebar.left`, which presses key code 44 with Command, and whose tooltip is "Open or
    // close the side menu". Why: the bar draws the entry as it is, so its title, symbol, key and tooltip are what the
    // user sees and presses. Key code 44 is the slash key (kVK_ANSI_Slash, 0x2C), so Command+/ is the key.
    @Test("the Rex preset holds a Side Menu button that presses Command+/ and has its own tooltip")
    func sideMenuButtonHasItsTitleSymbolKeyAndTooltip() throws {
        let rex = try BarViewsFixtures.preset(BarViewsFixtures.rexID)
        let entry = try #require(
            rex.buttons.first(where: { $0.item.id == "app.rex.side-menu" }), "Rex holds the side-menu button")
        #expect(entry.item.title == "Side Menu", "the title")
        #expect(entry.item.symbol == "sidebar.left", "the symbol")
        #expect(
            entry.item.kind == .button(.keystroke(keyCode: 44, modifiers: [.command])), "the key and modifier"
        )
        #expect(entry.help == "Open or close the side menu", "the tooltip")
    }

    // Input: the entries of the Rex preset in bar order, and the width of the Side Menu entry. Expected: Sessions, then
    // the Side Menu button, then the first gap, and the button is four grid units wide, 82 points. Why: the button sits
    // beside the session picker, ahead of the gap that starts the split buttons, and four units is the size Sessions
    // takes beside it.
    @Test("the Side Menu button sits right after Sessions and before the first gap, four units wide")
    func sideMenuSitsRightAfterSessionsAtFourUnits() throws {
        let rex = try BarViewsFixtures.preset(BarViewsFixtures.rexID)
        let ids = rex.buttons.map(\.item.id)
        let sessions = try #require(ids.firstIndex(of: "app.rex.sessions"), "Rex holds the Sessions button")
        #expect(
            Array(ids.dropFirst(sessions).prefix(3)) == [
                "app.rex.sessions", "app.rex.side-menu", "app.rex.gap1"
            ],
            "Sessions, then Side Menu, then the first gap")
        let entry = try #require(
            rex.buttons.first(where: { $0.item.id == "app.rex.side-menu" }), "Rex holds the side-menu button")
        #expect(entry.item.width == .fixed(WidthUnits.width(units: 4)), "four grid units, 82 points")
    }

    // Input: the Rex app view at the standard bar width, `BarScale.designWidth`, which is 1512 design points, the width
    // the bar is designed for at every scale, on page 0. Expected: the full row fits, so the view is not compact and
    // every item shows its label as it is; the view is one page with no More; and the Side Menu label is one of the
    // labels on that page. Why: a view that compacts or pages hides labels from the user, so the new button must not
    // push Rex's row past the standard width.
    @Test("the Rex view at the standard bar width shows every label on one page, Side Menu included")
    func rexViewAtStandardWidthShowsLabelsOnOnePage() throws {
        let rex = try BarViewsFixtures.preset(BarViewsFixtures.rexID)
        let width = BarScale.designWidth
        let fit = AppViewFit.fit(rex.items, keptTitles: rex.keptTitles, width: width, page: 0)
        #expect(!fit.isCompact, "the full row fits, so no label is cut")
        #expect(fit.pageCount == 1, "the view is one page")
        let content = AppViewContent(preset: rex, width: width, page: 0)
        #expect(content.items == rex.items, "every item shows as it is, with its label")
        #expect(!content.items.contains { $0.id == AppViewFit.moreID }, "one page has no More")
        #expect(
            content.items.contains { $0.id == "app.rex.side-menu" && $0.title == "Side Menu" },
            "the Side Menu label is one of the labels on the page")
    }
}
