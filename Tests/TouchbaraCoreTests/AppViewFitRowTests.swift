import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The row a bar draws of a view, full or compact and never paged, which is the one rule an app copy and
/// the app view both take their items from, so the two draw the same pixels and the labels come back on a
/// wider bar. The numbers are the app's own: an item takes its preferred width, a row takes one gap of
/// `BarMargins.gap`, 6 points, per item, the right-end block `[pin][gap][switch]`, 38 + 6 + 148 = 192
/// points, and the two edge insets of 14 points, so a row of no items needs 220 points and a row that
/// needs exactly the width fits. One that needs more goes compact, whether or not the compact row fits,
/// and it never pages and never ends with a More. Every width a test asks for is worked out through
/// `AppViewFit.rowWidth(of:)` and never typed in, so a test says the rule it checks and not a number that
/// could drift.
@Suite("The full or compact row of a view")
struct AppViewFitRowTests {
    /// The width the plain buttons of these tests take, 3 grid units, 60 points, every row here is of.
    private static let plainButtonWidth = WidthUnits.width(units: 3)

    /// One button of `points` with a symbol and a title, the shape a compact row shortens to its symbol.
    private func button(
        id: String, title: String = "", points: CGFloat, symbol: String? = "square"
    ) -> BarItem {
        BarItem(
            id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: title, symbol: symbol,
            width: .fixed(points))
    }

    /// One plain spacer of 1 unit, 16 points, with no symbol. A spacer is a gap, so nothing shortens it.
    private func plainSpacer(id: String) -> BarItem {
        BarItem(id: id, kind: .spacer, width: .fixed(WidthUnits.width(units: 1)))
    }

    /// `count` plain buttons of 60 points, ids `b0` to `b<count - 1>`, in order: the row each test checks.
    private func buttons(_ count: Int) -> [BarItem] {
        (0..<count).map {
            button(id: "b\($0)", title: "Button \($0)", points: Self.plainButtonWidth)
        }
    }

    /// Input: no items at all, and two buttons of 60 points each. Expected: a row of no items needs 220
    /// points, the block, 38 + 6 + 148 = 192, and the two insets of 14, 28, and a row of the two buttons
    /// needs 120 of widths, 2 gaps of 6, the block and the insets, 352 points. Why: a bar always draws the
    /// block and keeps the two insets, and every placed thing takes a gap, so the width a row needs is its
    /// items and their gaps plus the 220 points the bar holds back, whatever the items are.
    @Test("the width a row needs is its items, one gap each, the block and the insets")
    func rowWidthIsItsItemsOneGapEachTheBlockAndTheInsets() {
        #expect(ItemDefaults.pinWidth + BarMargins.gap + ItemDefaults.groupSwitchWidth == 192)
        #expect(2 * BarMargins.edgeInset == 28)
        #expect(AppViewFit.rowWidth(of: []) == 220)
        let two = [button(id: "one", points: 60), button(id: "two", points: 60)]
        #expect(AppViewFit.rowWidth(of: two) == 120 + 2 * BarMargins.gap + 220)
        #expect(AppViewFit.rowWidth(of: two) == 352)
    }

    /// Input: three plain buttons of 60 points, whose row needs 180 of widths, 18 of gaps, the block,
    /// 192, and the insets, 28, which is 418 points, in bars 418 and 518 points wide. Expected: the three
    /// items unchanged, in order, and not compact, at both widths. Why: a row that needs no more than the
    /// width is shown whole, and a row that needs exactly the width fits, so a copy at that width holds its
    /// items and shows their titles.
    @Test("a row is full at exactly the width it needs, and at any width past it")
    func rowIsFullAtExactlyTheWidthItNeedsAndAtAnyWidthPastIt() {
        let items = buttons(3)
        let needed = AppViewFit.rowWidth(of: items)
        #expect(needed == 180 + 3 * BarMargins.gap + 220)
        #expect(needed == 418)
        for width in [needed, needed + 100] {
            let row = AppViewFit.row(of: items, keptTitles: [], width: width)
            #expect(row.items == items)
            #expect(row.items.count == 3)
            #expect(!row.isCompact)
        }
    }

    /// Input: a button with a symbol and no kept title, "Plain" of 60 points, a kept button, "Kept" of
    /// 60 points, a plain spacer of 16 points and a button with no symbol, "Esc" of 60 points, in a bar one
    /// point less than the width their row needs, 196 of widths, 24 of gaps, the block, 192, and the
    /// insets, 28, which is 440 points, so 439. Expected: the row is compact and holds all four items,
    /// "Plain" with no title at 2 units, 38 points, and "Kept", the spacer and "Esc" each unchanged. Why:
    /// a compact row shortens one thing only, an item that has an icon and was not kept, to its icon alone,
    /// so a kept title, a spacer and a button with no icon left cannot be shortened and stay as they are.
    @Test("one point narrower the row goes compact and only an unkept button is shortened")
    func onePointNarrowerTheRowGoesCompactAndOnlyAnUnkeptButtonIsShortened() {
        let plain = button(id: "plain", title: "Plain", points: 60)
        let kept = button(id: "kept", title: "Kept", points: 60)
        let spacer = plainSpacer(id: "gap")
        let wordless = button(id: "esc", title: "Esc", points: 60, symbol: nil)
        let items = [plain, kept, spacer, wordless]
        let needed = AppViewFit.rowWidth(of: items)
        #expect(needed == 196 + 4 * BarMargins.gap + 220)
        let row = AppViewFit.row(of: items, keptTitles: ["kept"], width: needed - 1)
        #expect(row.isCompact)
        #expect(row.items.count == items.count)
        #expect(row.items[0].id == "plain")
        #expect(row.items[0].kind == plain.kind)
        #expect(row.items[0].symbol == "square")
        #expect(row.items[0].title == "")
        #expect(row.items[0].width == .fixed(WidthUnits.width(units: 2)))
        #expect(row.items[1] == kept)
        #expect(row.items[2] == spacer)
        #expect(row.items[3] == wordless)
    }

    /// Input: 30 plain buttons of 60 points, and no items at all, each in a bar 0 points wide, where not
    /// even the block and the insets, 220 points, fit. Expected: the compact row at both, all 30 buttons at
    /// 38 points and no More, and the empty row with no items, each with `isCompact` true. Why: a width of
    /// 0 never fits, so the rule answers the compact row whether or not that fits, and it never cuts a row
    /// into pages and never adds the More, which is what a copy has to hold: every item of the view it was
    /// copied from, or none of them.
    @Test("a width of 0 never fits, so the row is the compact row and it never pages")
    func aWidthOfZeroIsTheCompactRowAndItNeverPages() {
        let items = buttons(30)
        let row = AppViewFit.row(of: items, keptTitles: [], width: 0)
        #expect(row.isCompact)
        #expect(row.items.count == items.count)
        #expect(row.items.allSatisfy { $0.id != AppViewFit.moreID })
        #expect(row.items.allSatisfy { $0.width == .fixed(WidthUnits.width(units: 2)) })
        // Input: the same 30 buttons asked of the fit at that width. Expected: more than one page. Why:
        // paging is the app view's way out of a bar too narrow for its items, and a copy is never paged.
        #expect(AppViewFit.fit(items, keptTitles: [], width: 0, page: 0).pageCount > 1)
        // Input: no items at all in a bar 0 points wide, where the block and insets alone, 220, do not fit.
        // Expected: no items and compact. Why: an empty row has nothing to shorten, and it still does not.
        let empty = AppViewFit.row(of: [], keptTitles: [], width: 0)
        #expect(empty.items.isEmpty)
        #expect(empty.isCompact)
    }

    /// Input: six plain buttons of 60 points, whose full row needs 360 of widths, 36 of gaps, the block,
    /// 192, and the insets, 28, which is 616 points, and whose compact row needs 228 of widths and the same
    /// 36, 192 and 28, which is 484 points, each width asked of the rule and of the fit. Expected: at 616 the
    /// answer is the whole row, not compact, and at 484 it is the compact row, compact, and at both widths
    /// the fit answers the same items and the same `isCompact` on one page. Why: the bar and the fit checks
    /// take their items from this one rule, so the two must not disagree about what a view shows at a width.
    @Test("the rule and the fit answer the same items and the same compactness")
    func theRuleAndTheFitAnswerTheSameItemsAndTheSameCompactness() {
        let items = buttons(6)
        let compactRow = AppViewFit.row(of: items, keptTitles: [], width: 0)
        let full = AppViewFit.rowWidth(of: items)
        let compact = AppViewFit.rowWidth(of: compactRow.items)
        #expect(full == 616)
        #expect(compact == 484)
        for width in [full, compact] {
            let row = AppViewFit.row(of: items, keptTitles: [], width: width)
            let fit = AppViewFit.fit(items, keptTitles: [], width: width, page: 0)
            #expect(row.items == fit.items)
            #expect(row.isCompact == fit.isCompact)
            #expect(fit.pageCount == 1)
        }
        // Input: the same six buttons in a bar one point less than the 484 the compact row needs. Expected:
        // the fit cuts them into pages, while the rule still answers the compact row with all six items.
        // Why: a row is full or compact and never paged, so one point too few makes it compact, not shorter.
        #expect(AppViewFit.fit(items, keptTitles: [], width: compact - 1, page: 0).pageCount > 1)
        let onePointLess = AppViewFit.row(of: items, keptTitles: [], width: compact - 1)
        #expect(onePointLess.items == compactRow.items)
        #expect(onePointLess.isCompact)
    }

    /// Input: three plain buttons of 60 points, whose row needs 180 of widths, 18 of gaps, the block, 192,
    /// and the insets, 28, which is 418 points, and the same row with its middle button widened by 40 points
    /// to 100. Expected: the wider row needs 458 points, 40 more, so at 418, the width the plain row needed
    /// exactly, the wider row is now compact, and at 458 it is full again with its items unchanged. Why: a
    /// row counts an item at its preferred width, so a resize moves the boundary with it, and what a copy
    /// draws follows the widths its own items ask for.
    @Test("a resized item counts at its preferred width, so the boundary moves with it")
    func aResizedItemCountsAtItsPreferredWidthSoTheBoundaryMovesWithIt() {
        let items = buttons(3)
        let before = AppViewFit.rowWidth(of: items)
        var wider = items
        wider[1] = button(id: "b1", title: "Button 1", points: 100)
        let after = AppViewFit.rowWidth(of: wider)
        #expect(before == 418)
        #expect(after == before + 40)
        #expect(AppViewFit.row(of: wider, keptTitles: [], width: before).isCompact)
        let full = AppViewFit.row(of: wider, keptTitles: [], width: after)
        #expect(!full.isCompact)
        #expect(full.items == wider)
    }

    /// Input: three plain buttons, and rows of them built by hand and by the rule. Expected: two rows of
    /// the same items and the same compactness are equal, a row that differs in `isCompact` alone is not
    /// equal to the row it came from, a row of four items is not equal to a row of three, and the row the
    /// rule answers at the exact width is the row built by hand of the same items and `isCompact` false.
    /// Why: a `Row` is a value the bar, the fit checks and the Settings counts all compare, so it compares
    /// by its items and by whether it is compact, and by nothing else.
    @Test("two rows are equal when their items and their compactness are the same")
    func twoRowsAreEqualWhenTheirItemsAndTheirCompactnessAreTheSame() {
        let items = buttons(3)
        let full = AppViewFit.Row(items: items, isCompact: false)
        #expect(full == AppViewFit.Row(items: items, isCompact: false))
        #expect(full != AppViewFit.Row(items: items, isCompact: true))
        #expect(full != AppViewFit.Row(items: buttons(4), isCompact: false))
        let drawn = AppViewFit.row(of: items, keptTitles: [], width: AppViewFit.rowWidth(of: items))
        #expect(drawn == full)
    }
}
