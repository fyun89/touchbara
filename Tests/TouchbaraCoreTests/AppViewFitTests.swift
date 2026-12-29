import CoreGraphics
import Testing

@testable import TouchbaraCore

/// How much of a view's items a bar of a given width shows: the items it shows, the page it shows and
/// whether the view is compact. The rule is pure and the numbers are the app's own. An item takes its
/// preferred width. A row of `n` items needs those widths, `n` gaps of 6 (`BarMargins.gap`), the right-end
/// block `[pin][gap][switch]`, 38 + 6 + 148 = 192 points (`ItemDefaults.pinWidth` and
/// `ItemDefaults.groupSwitchWidth`), and the two edge insets of 14 (`BarMargins.edgeInset`), 28 in all. A row
/// of no items needs the block and the insets only, 220 points. Every test states its input, the width the
/// row needs by that rule and the answer the fit must give, so each number can be checked by hand.
@Suite("When a view is fitted to the width of the bar")
struct AppViewFitTests {
    /// One button of `points` with a symbol, which is what a compact row shortens to its symbol alone.
    private func button(
        id: String, title: String = "", points: CGFloat, symbol: String? = "square"
    ) -> BarItem {
        BarItem(
            id: id, kind: .button(.mediaKey(.previous)), title: title, symbol: symbol, width: .fixed(points))
    }

    /// One plain spacer of 1 unit, 16 points, with no symbol. A spacer is a gap, so nothing shortens it.
    private func plainSpacer(id: String) -> BarItem {
        BarItem(id: id, kind: .spacer, width: .fixed(WidthUnits.width(units: 1)))
    }

    /// The Chrome row: thirteen items in the order the app's Chrome view shows them, ten buttons of 5, 5, 5,
    /// 5, 4, 4, 5, 5, 4 and 6 units, and three spacers of 1 unit after the fourth, the sixth and the ninth
    /// buttons. The buttons are 996 points and the spacers 48, so the items are 1044 points wide.
    private func chromeRow() -> [BarItem] {
        let units: [Int?] = [5, 5, 5, 5, nil, 4, 4, nil, 5, 5, 4, nil, 6]
        return units.enumerated().map { index, itemUnits in
            guard let itemUnits else {
                return plainSpacer(id: "chrome\(index)")
            }
            return button(
                id: "chrome\(index)", title: "Chrome \(index)", points: WidthUnits.width(units: itemUnits))
        }
    }

    /// The width the plain buttons of the paging rows take: 3 units, 60 points.
    private static let plainButtonWidth = WidthUnits.width(units: 3)

    /// `count` plain buttons of 60 points, ids `b0` to `b<count - 1>`, in order: the rows the paging tests
    /// cut into pages.
    private func buttons(_ count: Int) -> [BarItem] {
        (0..<count).map {
            button(id: "b\($0)", title: "Button \($0)", points: Self.plainButtonWidth)
        }
    }

    /// `count` plain buttons of 60 points with a plain spacer of 16 points between every two of them, so
    /// `count` buttons and `count - 1` spacers and a page cut lands on a spacer often.
    private func buttonsSplitBySpacers(_ count: Int) -> [BarItem] {
        (0..<count).flatMap { index in
            let next = self.button(id: "b\(index)", title: "Button \(index)", points: Self.plainButtonWidth)
            return index == 0 ? [next] : [plainSpacer(id: "s\(index - 1)"), next]
        }
    }

    /// The More a page ends with, as the rule writes it: a plain item of the spacer kind, so the layout gives
    /// it the width of a button, with the page it opens named in its title so a reused cell is not equal.
    private func more(_ title: String) -> BarItem {
        BarItem(id: AppViewFit.moreID, kind: .spacer, title: title, symbol: nil, width: .fixed(38))
    }

    /// Every page of the fit at `width`, the More each page ends with included, in the order the bar shows
    /// them. The helper calls `fit` once per page, so it reads the pages the type answers and cannot
    /// disagree with them.
    private func pages(_ items: [BarItem], width: CGFloat) -> [[BarItem]] {
        let pageCount = AppViewFit.fit(items, keptTitles: [], width: width, page: 0).pageCount
        return (0..<pageCount).map {
            AppViewFit.fit(items, keptTitles: [], width: width, page: $0).items
        }
    }

    /// The items of every page without the More each page ends with, pages in order: everything a paged bar
    /// shows across its pages, in the order it shows it, which is how a test checks that no item is lost or
    /// shown twice.
    private func pagedItems(_ items: [BarItem], width: CGFloat) -> [BarItem] {
        pages(items, width: width).flatMap { page in
            page.filter { $0.id != AppViewFit.moreID }
        }
    }

    /// The widths the items ask for added up, which is how a test checks the widths a row is built of.
    private func totalWidth(_ items: [BarItem]) -> CGFloat {
        items.reduce(0) { $0 + $1.width.preferred }
    }

    /// Whether an item is a spacer, the one kind a page may neither start with nor end with before its More.
    private func isSpacer(_ item: BarItem) -> Bool {
        if case .spacer = item.kind {
            return true
        }
        return false
    }

    @Test("the Chrome row is full at exactly the width it needs")
    func chromeIsFullAtItsExactWidth() {
        // Input: the Chrome row, 1044 points of items, in a bar 1342 points wide, which is the width the row
        // needs: 1044 of items, 13 gaps of 6, 78, the right-end block, 192, and the two insets, 28.
        // Expected: the items unchanged, page 0, one page, not compact.
        // Why: a row that needs no more than the width is full, and a row that needs exactly the width fits.
        let items = chromeRow()
        let fit = AppViewFit.fit(items, keptTitles: [], width: 1342, page: 0)
        #expect(fit.items == items)
        #expect(fit.page == 0)
        #expect(fit.pageCount == 1)
        #expect(!fit.isCompact)
    }

    @Test("one point narrower the Chrome row goes compact and its buttons keep id, kind and symbol")
    func chromeGoesCompactOnePointNarrower() {
        // Input: the Chrome row in a bar 1341 points wide, one point less than the 1342 the row needs.
        // Expected: compact, page 0, one page, and the same 13 items in the same order: every one of the ten
        // buttons with no title at 38 points, keeping its id, its kind and its symbol, and the three spacers
        // equal to the spacers of the input.
        // Why: a button that is not kept shows its symbol alone, and a spacer has no title and no symbol to
        // shorten, so it stays a spacer of 16 points.
        let items = chromeRow()
        let fit = AppViewFit.fit(items, keptTitles: [], width: 1341, page: 0)
        #expect(fit.isCompact)
        #expect(fit.page == 0)
        #expect(fit.pageCount == 1)
        #expect(fit.items.count == 13)
        for (before, after) in zip(items, fit.items) {
            if isSpacer(before) {
                #expect(after == before)
            } else {
                #expect(after.id == before.id)
                #expect(after.kind == before.kind)
                #expect(after.symbol == before.symbol)
                #expect(after.title == "")
                #expect(after.width == .fixed(38))
            }
        }
    }

    @Test("the compact Chrome row spans 726 points, so 1280 is compact and not paged")
    func compactChromeSpansSevenHundredTwentySix() {
        // Input: the Chrome row in a bar 1280 points wide. Expected: the compact items add up to 428 points,
        // ten buttons of 38 and three spacers of 16, and the row needs 428 + 78 of gaps (13 of 6) + 192 of
        // block + 28 of insets = 726 points, which is under 1280.
        // Why: the compact row fits, so the view is compact on one page and its items are never cut.
        let fit = AppViewFit.fit(chromeRow(), keptTitles: [], width: 1280, page: 0)
        let itemWidths = totalWidth(fit.items)
        #expect(itemWidths == 428)
        #expect(itemWidths + 78 + 192 + 28 == 726)
        #expect(itemWidths + 78 + 192 + 28 <= 1280)
        #expect(fit.isCompact)
        #expect(fit.page == 0)
        #expect(fit.pageCount == 1)
    }

    @Test("a kept title keeps its words and its width when the row goes compact")
    func keptTitlesKeepTheirWordsAndWidth() {
        // Input: the Chrome row with the buttons "chrome2" and "chrome5" carrying the words "Plan" and "Run"
        // at 100 points each, their ids in keptTitles, in a bar 1280 points wide. The items are then
        // 1058 points, so the full row needs 1058 + 78 + 192 + 28 = 1356, more than 1280.
        // Expected: compact, one page, "Plan" and "Run" keeping their titles and their 100 points, the eight
        // other buttons at 38 points with no title, and the spacers as they were.
        // Why: a kept title is the one reason a button keeps its words and its configured width instead of
        // its symbol alone.
        var items = chromeRow()
        items[2] = button(id: "chrome2", title: "Plan", points: 100)
        items[5] = button(id: "chrome5", title: "Run", points: 100)
        let fit = AppViewFit.fit(items, keptTitles: ["chrome2", "chrome5"], width: 1280, page: 0)
        #expect(fit.isCompact)
        #expect(fit.pageCount == 1)
        #expect(fit.items.count == 13)
        #expect(fit.items[2].title == "Plan")
        #expect(fit.items[2].width == .fixed(100))
        #expect(fit.items[2].symbol == "square")
        #expect(fit.items[5].title == "Run")
        #expect(fit.items[5].width == .fixed(100))
        #expect(fit.items[5].symbol == "square")
        for (index, shown) in fit.items.enumerated() where index != 2 && index != 5 {
            if isSpacer(items[index]) {
                #expect(shown == items[index])
            } else {
                #expect(shown.id == items[index].id)
                #expect(shown.title == "")
                #expect(shown.width == .fixed(38))
            }
        }
    }

    @Test("a button without a symbol keeps its title when the row goes compact")
    func anItemWithoutASymbolKeepsItsTitleWhenCompact() {
        // Input: a button with a symbol, "Play" of 60 points, and a button with no symbol, "Esc" of 60
        // points, in a bar 340 points wide. The full row needs 120 + 12 + 192 + 28 = 352, more than 340, and
        // the compact row needs 38 + 60 + 12 + 220 = 330, so the row goes compact.
        // Expected: "Play" at 38 points with no title, keeping its id, kind and symbol, and "Esc" unchanged,
        // words and width.
        // Why: only a button with a symbol can be shortened to its symbol alone. A button with no symbol left
        // with no title would draw nothing at all.
        let play = button(id: "play", title: "Play", points: 60)
        let esc = button(id: "esc", title: "Esc", points: 60, symbol: nil)
        let fit = AppViewFit.fit([play, esc], keptTitles: [], width: 340, page: 0)
        #expect(fit.isCompact)
        #expect(fit.pageCount == 1)
        #expect(
            fit.items[0]
                == BarItem(
                    id: "play", kind: .button(.mediaKey(.previous)), title: "", symbol: "square",
                    width: .fixed(38)))
        #expect(fit.items[1] == esc)
    }

    @Test("an empty view is full at the narrowest width the right-end block leaves")
    func anEmptyViewIsFull() {
        // Input: no items at all, in a bar 220 points wide and again in a 1342 point bar. 220 is the exact
        // width a row of no items needs, the block 38 + 6 + 148, 192, and the two insets, 28.
        // Expected: no items, page 0, one page, not compact, at both widths.
        // Why: an empty view has nothing to compact and nothing to page, so the row is as it always is, the
        // block alone, and 220 points is the exact width that row needs. A bar narrower than that, 200 for
        // example, does not even hold the block, so the empty row does not fit there either.
        let items: [BarItem] = []
        for width in [CGFloat(220), CGFloat(1342)] {
            let fit = AppViewFit.fit(items, keptTitles: [], width: width, page: 0)
            #expect(fit.items == items)
            #expect(fit.page == 0)
            #expect(fit.pageCount == 1)
            #expect(!fit.isCompact)
        }
    }

    @Test("the full and the compact boundaries are inclusive at both ends")
    func fullAndCompactBoundariesAreInclusive() {
        // Input: three plain buttons of 60 points, whose full row needs 180 + 18 + 192 + 28 = 418 points, in
        // bars 418 and 417 points wide. Expected: at 418 the view is full, the items unchanged and not
        // compact; at 417 it is compact on one page, three buttons of 38 points, a row that needs
        // 114 + 18 + 220 = 352 points.
        // Why: a row that needs exactly the width fits, and one point less is one point too few.
        let three = buttons(3)
        let exact = AppViewFit.fit(three, keptTitles: [], width: 418, page: 0)
        #expect(exact.items == three)
        #expect(!exact.isCompact)
        #expect(exact.pageCount == 1)
        let narrower = AppViewFit.fit(three, keptTitles: [], width: 417, page: 0)
        #expect(narrower.isCompact)
        #expect(narrower.pageCount == 1)
        #expect(narrower.items.allSatisfy { $0.title == "" && $0.width == .fixed(38) })
        // Input: six plain buttons of 60 points, whose compact row needs 228 + 36 + 220 = 484 points, in bars
        // 484 and 483 points wide. Expected: at 484 the view is compact on one page, and at 483 the compact
        // row does not fit either, so the buttons are cut into pages.
        // Why: 484 is the exact width the compact row needs, and the paging that follows is what a bar with
        // too many buttons falls back to.
        let six = buttons(6)
        let compact = AppViewFit.fit(six, keptTitles: [], width: 484, page: 0)
        #expect(compact.isCompact)
        #expect(compact.pageCount == 1)
        let tooNarrow = AppViewFit.fit(six, keptTitles: [], width: 483, page: 0)
        #expect(tooNarrow.isCompact)
        #expect(tooNarrow.pageCount > 1)
    }

    @Test("thirty buttons are cut into six pages that cover each button once, in order")
    func thirtyButtonsPageAndCoverEachOnceInOrder() {
        // Input: 30 plain buttons of 60 points in a bar 484 points wide, where a page holds five buttons and
        // the More: six things of 38 points, 6 gaps of 6, the block, 192, and the insets, 28, which is
        // 228 + 36 + 192 + 28 = 484 points, while a sixth button would need 266 + 42 + 220 = 528.
        // Expected: six pages, compact, every page five buttons and then the More, the More of the spacer
        // kind at 38 points with the id `AppViewFit.moreID`, and the buttons of all six pages ids b0 to b29
        // in order, each once, each with no title at 38 points.
        // Why: the pages are cut of the compact widths, and every button belongs to exactly one page, in the
        // order the row shows it.
        let items = buttons(30)
        let everyPage = pages(items, width: 484)
        #expect(everyPage.count == 6)
        for (index, page) in everyPage.enumerated() {
            #expect(page.count == 6)
            #expect(page.dropLast().allSatisfy { $0.title == "" && $0.width == .fixed(38) })
            #expect(page.last == more("More buttons, page \(index + 1) of 6"))
        }
        #expect(pagedItems(items, width: 484).map { $0.id } == (0..<30).map { "b\($0)" })
    }

    @Test("one point narrower each page holds one fewer button, so eight pages are needed")
    func onePointNarrowerPageHoldsOneFewer() {
        // Input: the same 30 buttons in a bar 483 points wide. Five buttons and the More need 484, so a page
        // holds four buttons and the More: five things of 38 points, 5 gaps of 6, the block, 192, and the
        // insets, 28, which is 190 + 30 + 220 = 440 points, and a fifth button would need 484.
        // Expected: eight pages, seven of four buttons and the More, and the last of the two buttons that
        // are left, two buttons and the More, the buttons of all pages still b0 to b29 in order.
        // Why: one point less takes one button out of every page, so the same row needs two more pages.
        let items = buttons(30)
        let everyPage = pages(items, width: 483)
        #expect(everyPage.count == 8)
        for page in everyPage.dropLast() {
            #expect(page.count == 5)
        }
        #expect(everyPage.last?.count == 3)
        #expect(everyPage.last?.dropLast().map { $0.id } == ["b28", "b29"])
        #expect(pagedItems(items, width: 483).map { $0.id } == (0..<30).map { "b\($0)" })
    }

    @Test("the More of a page names the page it opens")
    func moreNamesTheCurrentPage() {
        // Input: the same 30 buttons in the same 484 point bar, six pages, asked for pages 0, 1 and 5.
        // Expected: the More of page 0 reads "More buttons, page 1 of 6", of page 1 "More buttons, page 2 of
        // 6" and of page 5 "More buttons, page 6 of 6", so no two pages show the same More.
        // Why: the title carries the page, so a cell reused for another page is no longer equal to the item
        // it showed before, and its views are rebuilt with the new page in it.
        let items = buttons(30)
        let titles = (0..<6).map { page in
            AppViewFit.fit(items, keptTitles: [], width: 484, page: page).items.last?.title
        }
        #expect(titles[0] == "More buttons, page 1 of 6")
        #expect(titles[1] == "More buttons, page 2 of 6")
        #expect(titles[5] == "More buttons, page 6 of 6")
        #expect(Set(titles).count == 6)
    }

    @Test("the page index wraps, so a page past the last is the first and -1 is the last")
    func thePageIndexWraps() {
        // Input: 30 plain buttons of 60 points in a bar 484 points wide, six pages, asked for pages 6, 7 and
        // -1. Expected: page 6 answers page 0 with the items of page 0, page 7 answers page 1 with its items
        // and -1 answers page 5 with its items, the page count staying six at every index.
        // Why: the index is wrapped into 0..<pageCount, so a page switch past the last page comes back to the
        // first and "previous" from the first page goes to the last.
        let items = buttons(30)
        for (asked, expected) in [(6, 0), (7, 1), (-1, 5)] {
            let fit = AppViewFit.fit(items, keptTitles: [], width: 484, page: asked)
            let shown = AppViewFit.fit(items, keptTitles: [], width: 484, page: expected)
            #expect(fit.page == expected)
            #expect(fit.pageCount == 6)
            #expect(fit.items == shown.items)
        }
    }

    @Test("a page never starts with a spacer and never ends with one before its More")
    func aPageNeverStartsOrEndsWithASpacer() throws {
        // Input: 20 plain buttons of 60 points with a plain spacer of 16 points between every two of them, so
        // 20 buttons and 19 spacers, in a bar 400 points wide. The full row needs 1200 + 304 of items, 234 of
        // gaps (39 of 6) and 220 of block and insets, 1958 points, and the compact row needs 760 + 304, 234
        // and 220, 1518 points, so the row is cut into pages. At 400 a page takes four items, a button, a
        // spacer, a button and a spacer: 108 points of widths, the More, 38, 5 gaps of 6, 30, the block, 192,
        // and the insets, 28, which is 396 points, and a fifth item would need 146 + 38 + 36 + 220 = 440.
        // Expected: more than one page, ten of them by that rule, and on every page the first item is a
        // button and the item just before the More is a button, never a spacer.
        // Why: every cut of this row lands on a spacer, so the spacer a page ends with is dropped and not
        // carried on, and the spacer the next page would start with is skipped.
        let items = buttonsSplitBySpacers(20)
        let everyPage = pages(items, width: 400)
        #expect(everyPage.count > 1)
        for (index, page) in everyPage.enumerated() {
            let first = try #require(page.first)
            let beforeMore = try #require(page.dropLast().last)
            #expect(!isSpacer(first))
            #expect(!isSpacer(beforeMore))
            #expect(page.last == more("More buttons, page \(index + 1) of \(everyPage.count)"))
        }
        #expect(pagedItems(items, width: 400).filter { !isSpacer($0) }.count == 20)
    }

    @Test("a width too small for one button still gives one button per page")
    func aWidthTooSmallForOneButtonStillGivesOneButtonPerPage() {
        // Input: 5 plain buttons of 60 points in a bar 100 points wide, less than the right-end block and the
        // insets alone, 192 + 28 = 220 points. Expected: five pages, compact, each holding exactly two items,
        // its button and the More, the buttons b0 to b4 in order and each of them at 38 points.
        // Why: a page always takes at least one item that is not a spacer even when the width cannot hold one
        // button, so a bar too narrow for a button still shows its buttons, one per page, each with its More.
        let items = buttons(5)
        #expect(AppViewFit.fit(items, keptTitles: [], width: 100, page: 0).isCompact)
        let everyPage = pages(items, width: 100)
        #expect(everyPage.count == 5)
        for (index, page) in everyPage.enumerated() {
            #expect(page.count == 2)
            #expect(page[0].id == "b\(index)")
            #expect(page[0].title == "")
            #expect(page[0].width == .fixed(38))
            #expect(page[1] == more("More buttons, page \(index + 1) of 5"))
        }
        #expect(pagedItems(items, width: 100).map { $0.id } == ["b0", "b1", "b2", "b3", "b4"])
    }

    @Test("a row of only spacers that does not fit shows no item and no More")
    func aRowOfOnlySpacersThatDoesNotFitShowsNothing() {
        // Input: 40 plain spacers of 16 points, 640 points of widths, in a bar 300 points wide. The full row
        // needs 640 + 240 + 192 + 28 = 1100 points, and compacting leaves spacers alone, so the compact row
        // needs the same 1100.
        // Expected: one page, compact, holding no item at all, no spacer and no More.
        // Why: a page never starts with a spacer and there is nothing but spacers, so no page can take an
        // item, and a view that pages into one page shows no More. The group switch, which every row keeps,
        // is the way out of the app view.
        let spacers = (0..<40).map { plainSpacer(id: "s\($0)") }
        let fit = AppViewFit.fit(spacers, keptTitles: [], width: 300, page: 0)
        #expect(fit.isCompact)
        #expect(fit.page == 0)
        #expect(fit.pageCount == 1)
        #expect(fit.items.isEmpty)
    }

    @Test("a view that pages into one page shows no More and drops the spacers after its last button")
    func aViewThatPagesIntoOnePageShowsNoMore() {
        // Input: a button of 60 points, then three plain spacers of 16 points, in bars 330 and 329 points wide.
        // The compact row takes the button at 38 points and keeps the spacers, so it needs 38 + 48 = 86 points
        // of items, 4 gaps of 6, 24, the block, 192, and the insets, 28, which is 330 points.
        // Expected: at 330 the compact row fits, so all four items are shown, on one page and with no More. At
        // 329 it does not fit. The first page takes the button alone, since a page with a spacer and its More
        // would need 330 points. The three spacers after it are not shown, and there is no More, so the one
        // page holds the button alone, and asking for page 3 gives that same page.
        // Why: a More opens the next page, and a view that pages into one page has no next page, so no More is
        // drawn, and a page never ends with a spacer.
        let items = [
            button(id: "play", title: "Play", points: 60), plainSpacer(id: "s0"), plainSpacer(id: "s1"),
            plainSpacer(id: "s2")
        ]
        let whole = AppViewFit.fit(items, keptTitles: [], width: 330, page: 0)
        #expect(whole.isCompact)
        #expect(whole.pageCount == 1)
        #expect(whole.items.map { $0.id } == ["play", "s0", "s1", "s2"])
        let narrower = AppViewFit.fit(items, keptTitles: [], width: 329, page: 0)
        #expect(narrower.isCompact)
        #expect(narrower.page == 0)
        #expect(narrower.pageCount == 1)
        #expect(narrower.items.map { $0.id } == ["play"])
        #expect(AppViewFit.fit(items, keptTitles: [], width: 329, page: 3) == narrower)
    }

    /// How many items LayoutEngine drops from `items` in a bar of `width`, with the bar's own gap, edge inset,
    /// group switch and pin: the call the bar makes for the items it draws.
    private func droppedByLayout(_ items: [BarItem], width: CGFloat) -> Int {
        LayoutEngine.layout(
            items, width: width, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset,
            switchWidth: ItemDefaults.groupSwitchWidth, pinWidth: ItemDefaults.pinWidth
        ).dropped
    }

    @Test("LayoutEngine keeps the Chrome row whole at 1342 and drops its last button at 1341")
    func layoutAgreesWithTheFullBoundary() {
        // Input: the Chrome row laid out by LayoutEngine with the bar's gap, edge inset, group switch and pin,
        // in a bar 1342 points wide and in one 1341 points wide.
        // Expected: nothing dropped at 1342, the width the fit calls the row full at, and one item dropped at
        // 1341, the last button of 126 points, since the fit calls the row not full there.
        // Why: LayoutEngine is the layout that drops items from the bar, so it must agree with the fit at this
        // boundary. If the two rules drifted apart, the fit would show a full row that the bar cuts short.
        let row = chromeRow()
        #expect(droppedByLayout(row, width: 1342) == 0)
        #expect(droppedByLayout(row, width: 1341) == 1)
    }

    @Test("LayoutEngine keeps every page the fit shows whole, its More included")
    func layoutKeepsEveryPageWhole() {
        // Input: the 30 buttons of 60 points in bars 484 and 483 points wide, and the 20 buttons split by 19
        // spacers in a bar 400 points wide, each cut into pages by the fit.
        // Expected: every row is cut into more than one page, and LayoutEngine drops nothing from any page at
        // the width it was cut for, its More included.
        // Why: a page the fit shows must fit the bar whole. If the fit's page width drifted from LayoutEngine's,
        // LayoutEngine would drop the More or a button from a page the fit says fits.
        let rows: [(items: [BarItem], width: CGFloat)] = [
            (buttons(30), 484), (buttons(30), 483), (buttonsSplitBySpacers(20), 400)
        ]
        for row in rows {
            let everyPage = pages(row.items, width: row.width)
            #expect(everyPage.count > 1)
            for page in everyPage {
                #expect(droppedByLayout(page, width: row.width) == 0)
            }
        }
    }
}
