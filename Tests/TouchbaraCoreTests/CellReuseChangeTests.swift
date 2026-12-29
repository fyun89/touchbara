import Testing

@testable import TouchbaraCore

@Suite("When a bar layer changes an item's views while the item's resize goes on")
struct CellReuseChangeTests {
    /// The item `id` with the given kind, title and width. The defaults are the button shown before, whose id is the
    /// one the tests below resize.
    private func item(
        id: String = "brightness", kind: ItemKind = .button(.mediaKey(.previous)), title: String = "Dim",
        width: ItemWidth = .fixed(40)
    ) -> BarItem {
        BarItem(id: id, kind: kind, title: title, symbol: "sun.min", width: width)
    }

    @Test("an item that is still exactly the same keeps its views while its resize goes on")
    func unchangedResizedItemKeepsItsViews() {
        // Input: the item being resized, shown before and now equal in every field. Expected: `keep`, so its views and
        // its overlay stay where they are.
        #expect(CellReuse.change(shown: item(), next: item(), resizingID: "brightness") == .keep)
    }

    @Test("an item that is unchanged keeps its views when no resize goes on")
    func unchangedItemWithNoResizeKeepsItsViews() {
        // Input: the same item shown before and now, and no resize. Expected: `keep`.
        #expect(CellReuse.change(shown: item(), next: item(), resizingID: nil) == .keep)
    }

    @Test("the item a resize changes gets a new item view, and its overlay is kept")
    func resizedItemGetsANewItemView() {
        // Input: the item being resized, shown at 40 pt and now at 60 pt. Expected: `replaceItemView`, so the overlay
        // that holds the press stays and only the item view is built again.
        #expect(
            CellReuse.change(shown: item(), next: item(width: .fixed(60)), resizingID: "brightness")
                == .replaceItemView)
    }

    @Test("a spacer that a resize changes gets a new item view as well")
    func resizedSpacerGetsANewItemView() {
        // Input: a spacer being resized, shown at 16 pt and now at 32 pt. Expected: `replaceItemView`.
        let narrow = item(id: "gap", kind: .spacer, width: .fixed(16))
        let wide = item(id: "gap", kind: .spacer, width: .fixed(32))
        #expect(CellReuse.change(shown: narrow, next: wide, resizingID: "gap") == .replaceItemView)
    }

    @Test("a resized item whose title changed also gets a new item view, with its overlay kept")
    func resizedItemWithAChangedTitleGetsANewItemView() {
        // Input: the item being resized, shown as "Dim" and now as "Brighter" at the same width. Expected:
        // `replaceItemView`, since any change of the item needs new views, and the overlay is kept either way.
        #expect(
            CellReuse.change(shown: item(), next: item(title: "Brighter"), resizingID: "brightness")
                == .replaceItemView)
    }

    @Test("another item that changes while a resize goes on is rebuilt, as it is with no resize")
    func otherItemChangedDuringAResizeIsRebuilt() {
        // Input: the item "volume" shown at 40 pt and now at 60 pt, while "brightness" is being resized. Expected:
        // `rebuild`, since only the item being resized keeps its overlay.
        let before = item(id: "volume", width: .fixed(40))
        let after = item(id: "volume", width: .fixed(60))
        #expect(CellReuse.change(shown: before, next: after, resizingID: "brightness") == .rebuild)
    }

    @Test("a changed item with no resize going on is rebuilt, as before")
    func changedItemWithNoResizeIsRebuilt() {
        // Input: the item shown at 40 pt and now at 60 pt, and no resize. Expected: `rebuild`.
        #expect(CellReuse.change(shown: item(), next: item(width: .fixed(60)), resizingID: nil) == .rebuild)
    }

    @Test("an item that was not shown before is built, not replaced, even while its resize goes on")
    func unshownItemDuringItsResizeIsRebuilt() {
        // Input: nothing was shown for the id being resized. Expected: `rebuild`, since there is no overlay to keep.
        #expect(CellReuse.change(shown: nil, next: item(), resizingID: "brightness") == .rebuild)
    }

    @Test("an id that only starts like the resized id is another item")
    func idPrefixIsNotTheResizedItem() {
        // Input: the item "brightness-2" changed while "brightness" is being resized. Expected: `rebuild`, since
        // the ids must be equal.
        let before = item(id: "brightness-2", width: .fixed(40))
        let after = item(id: "brightness-2", width: .fixed(60))
        #expect(CellReuse.change(shown: before, next: after, resizingID: "brightness") == .rebuild)
    }
}
