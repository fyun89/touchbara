import Testing

@testable import TouchbaraCore

@Suite("When a bar layer may keep an item's views")
struct CellReuseTests {
    /// The item with id `brightness`, built with the given appearance. The defaults are the item shown before.
    private func item(
        title: String = "Dim", symbol: String? = "sun.min", width: ItemWidth = .fixed(40)
    ) -> BarItem {
        BarItem(
            id: "brightness", kind: .button(.mediaKey(.previous)), title: title, symbol: symbol,
            width: width)
    }

    @Test("an item that is still exactly the same keeps its views")
    func unchangedItemKeepsItsViews() {
        // Input: the item shown before and the item now, equal in every field. Expected: the views are kept.
        #expect(CellReuse.keepsViews(shown: item(), next: item()))
    }

    @Test("an item whose width changed needs new views, since its views were built at the old width")
    func changedWidthNeedsNewViews() {
        // Input: the same id at a new width. Expected: new views.
        #expect(!CellReuse.keepsViews(shown: item(), next: item(width: .fixed(80))))
    }

    @Test("an item whose title or symbol changed needs new views")
    func changedAppearanceNeedsNewViews() {
        // Input: the same id with a new title, and then with a new symbol. Expected: new views both times.
        #expect(!CellReuse.keepsViews(shown: item(), next: item(title: "Brighter")))
        #expect(!CellReuse.keepsViews(shown: item(), next: item(symbol: "sun.max")))
    }

    @Test("an item that was not shown before needs new views")
    func newItemNeedsNewViews() {
        // Input: nothing was shown for this id. Expected: new views.
        #expect(!CellReuse.keepsViews(shown: nil, next: item()))
    }
}
