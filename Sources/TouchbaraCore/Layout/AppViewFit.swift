import CoreGraphics

/// How much of a view a bar of one width shows: the items it shows, the page it shows and whether the view is
/// compact. Pure, since it reads the items, the ids that were kept and the width only, and holds no state.
///
/// A bar always draws the right-end block, `[pin][gap][switch]`, 192 points, and keeps `BarMargins.edgeInset`
/// at each edge, so a row needs the widths of its items, one gap per item, the block and the two insets, 220
/// points for a row of no items. A row that needs no more than the width is shown whole, and one that needs
/// exactly the width fits. One that needs more goes compact: an item that is not a spacer, has an icon (a
/// symbol, the app icon or a picture) and was not kept shows its icon alone at `WidthUnits.width(units: 2)`,
/// while spacers, items with no icon and kept titles stay as they are, since none of them can be shortened.
/// A compact row that still needs more than the width is cut into pages, greedily and in order. A view of more
/// than one page ends every page with a More that names the page it opens, so a bar too narrow for a whole row
/// shows every item anyway, one page at a time. A view that pages into one page shows no More, since there is no
/// other page to open.
///
/// The same full or compact answer, with no page and no More, is `row(of:keptTitles:width:)`, which the bar
/// draws through and which the fit takes its own full and compact answers from. An app copy is drawn through
/// that row as well: it is compact wherever the app's built-in view is compact at that width, and otherwise
/// its own row, full when its own items fit and compact when they do not. A copy never draws labels where its
/// app's view draws icons.
public struct AppViewFit: Equatable, Sendable {
    /// A row of items a bar draws, and whether it draws them compactly. A row is never paged and never
    /// carries a More, so it holds every item of the view, or the compact form of every one of them.
    public struct Row: Equatable, Sendable {
        /// The items of the row in bar order, unchanged when the row is full and compacted when it is not.
        public let items: [BarItem]
        /// Whether the bar draws these items compactly, true of a row that needed more than the width.
        public let isCompact: Bool

        /// A row of `items`, drawn compactly or not as `isCompact` says.
        ///
        /// - Parameters:
        ///   - items: the items of the row, in bar order.
        ///   - isCompact: whether the bar draws them as compact items.
        public init(items: [BarItem], isCompact: Bool) {
            self.items = items
            self.isCompact = isCompact
        }
    }

    /// The id of the More that ends every page of a view of more than one page. It is the one item that is not
    /// of the view.
    public static let moreID = "app-more"

    /// What the bar shows: the items of the shown page when the view is paged, and the More last when there is
    /// more than one page.
    public let items: [BarItem]
    /// The shown page, 0-based and already wrapped into `0..<pageCount`.
    public let page: Int
    /// How many pages the view has, 1 when it is full or compact.
    public let pageCount: Int
    /// Whether the bar shows compact items, which is true of a compact view and of every paged page.
    public let isCompact: Bool

    /// The width an item takes in a compact row, 2 grid units, 38 points: an item shows its symbol alone.
    private static let compactWidth = WidthUnits.width(units: 2)

    /// The right-end block, `[pin][gap][switch]`, which every row of a bar carries: the pin, one gap and the
    /// group switch, 192 points. It is not an item, so no rule of the bar shortens or drops it.
    private static var rightEndBlockWidth: CGFloat {
        ItemDefaults.pinWidth + BarMargins.gap + ItemDefaults.groupSwitchWidth
    }

    /// What a bar of `width` shows of `items`, with `keptTitles` the ids of the items that keep their titles
    /// and their widths in a compact row.
    ///
    /// The whole row when the row fits, the compact row when that fits, and otherwise the compact items cut
    /// into pages of which `page` is shown, so `pageCount` is 1 for a full or compact view and the page count
    /// of a paged one. `page` is wrapped into `0..<pageCount`, so a page past the last is the first and -1 is
    /// the last. When the cut gives more than one page, the More of every page names that page and the count,
    /// which is why the pages are cut before the More is added to the shown one. When it gives one page, that
    /// page is shown with no More, since there is no other page to open. Its full and compact answers are the
    /// row `row(of:keptTitles:width:)` gives, so the bar and the fit cannot disagree about what a view shows.
    public static func fit(
        _ items: [BarItem], keptTitles: Set<String>, width: CGFloat, page: Int
    ) -> AppViewFit {
        let drawn = row(of: items, keptTitles: keptTitles, width: width)
        guard rowWidth(of: drawn.items) > width else {
            return AppViewFit(items: drawn.items, page: 0, pageCount: 1, isCompact: drawn.isCompact)
        }
        let built = pages(of: drawn.items, width: width)
        let count = built.count
        guard count > 1 else {
            return AppViewFit(items: built[0], page: 0, pageCount: 1, isCompact: true)
        }
        let shown = ((page % count) + count) % count
        let shownItems = built[shown] + [more(page: shown + 1, of: count)]
        return AppViewFit(items: shownItems, page: shown, pageCount: count, isCompact: true)
    }

    /// The full row of `items` at `width`, the one a bar draws: the items unchanged and not compact when the
    /// row fits, and otherwise the items compacted and compact, whether or not that compact row fits. A row
    /// is never cut into pages and never carries the More, so it holds every item of the view, which is what
    /// an app copy holds and what the fit answers for its full and compact cases. An app copy takes the row
    /// it draws from here, and takes its compact flag from the row of the preset items it is a copy of, so
    /// the copy is compact wherever its app's built-in view is compact.
    ///
    /// - Parameters:
    ///   - items: the items of the view, in bar order.
    ///   - keptTitles: the ids of the items that keep their titles and widths when the row goes compact.
    ///   - width: the width of the bar. A width of 0 never fits, so the answer there is the compact row.
    /// - Returns: the row a bar draws, full or compact.
    public static func row(of items: [BarItem], keptTitles: Set<String>, width: CGFloat) -> Row {
        if rowWidth(of: items) <= width {
            return Row(items: items, isCompact: false)
        }
        return Row(items: compacted(items, keeping: keptTitles), isCompact: true)
    }

    /// The width a row of `items` needs: the items at their preferred widths, one gap per item, the right-end
    /// block and the two edge insets. Every placed thing takes a gap, so the items of a row take as many gaps
    /// as they take things, and a row of no items needs the block and the insets alone, 220 points.
    static func rowWidth(of items: [BarItem]) -> CGFloat {
        let widths = items.reduce(0) { $0 + $1.width.preferred }
        let gaps = CGFloat(items.count) * BarMargins.gap
        return widths + gaps + rightEndBlockWidth + 2 * BarMargins.edgeInset
    }

    /// The width a page needs with the More it ends with: the width the row of its items needs, one more gap
    /// and the More itself. The More counts as one more item, so a page of `k` items takes `k + 1` gaps.
    private static func pageWidth(of items: [BarItem]) -> CGFloat {
        rowWidth(of: items) + BarMargins.gap + compactWidth
    }

    /// The items as the compact row shows them, in order: every item that is not a spacer, has an icon and was not
    /// kept shows its icon alone, and every other item stays as it is.
    private static func compacted(_ items: [BarItem], keeping keptTitles: Set<String>) -> [BarItem] {
        items.map { compact($0, kept: keptTitles.contains($0.id)) }
    }

    /// One item as the compact row shows it. A kept item, an item with no icon and a spacer stay unchanged, since a
    /// button with no icon left with no title would draw nothing. Any other item keeps every field but its title and
    /// its width: the title goes and the width becomes the compact width, so the icon is shown alone.
    private static func compact(_ item: BarItem, kept: Bool) -> BarItem {
        guard drawsIconAlone(item, kept: kept) else {
            return item
        }
        return item.copy(title: "", explicitWidth: .fixed(compactWidth))
    }

    /// Whether the compact row draws `item` as its icon alone: the item is not kept, has an icon and is not a spacer.
    /// The compact row and the edit overlays' resize grip both read this rule, so the grip cannot disagree with it.
    ///
    /// - Parameters:
    ///   - item: the item of a view, as the view stores it.
    ///   - kept: whether the view keeps the item's title and width.
    /// - Returns: true when the compact row blanks the item to its icon alone.
    static func drawsIconAlone(_ item: BarItem, kept: Bool) -> Bool {
        !kept && item.hasIconSource && !isSpacer(item)
    }

    /// Whether an item is a spacer, the one kind a compact row leaves alone, and the one kind a page may
    /// neither start with nor end with before its More.
    private static func isSpacer(_ item: BarItem) -> Bool {
        if case .spacer = item.kind {
            return true
        }
        return false
    }

    /// The compact items cut greedily into pages, in order, each without the More it ends with. Spacers left
    /// at the end build no page and are dropped, and items that are only spacers give one empty page, which
    /// the view shows with no item and no More. The group switch, which every row keeps, is the way out of an
    /// app view, so the bar can always be left without a More.
    ///
    /// Every page takes at least one item, so `start` moves on every round and the cutting always ends.
    private static func pages(of items: [BarItem], width: CGFloat) -> [[BarItem]] {
        var built: [[BarItem]] = []
        var start = 0
        while start < items.count, let cut = nextPage(of: items, from: start, width: width) {
            built.append(cut.items)
            start = cut.next
        }
        return built.isEmpty ? [[]] : built
    }

    /// One page of the items left, without the More it ends with, and the index the next page starts at, or
    /// nil when only spacers are left, which ends the cutting.
    ///
    /// A page starts at the first item that is not a spacer, since a page never begins with a spacer, then
    /// takes items while the width holds them beside its More, and always takes the first item even when the
    /// width cannot hold one button, so a bar too narrow for a button still shows one button per page. It
    /// never ends with a spacer either, and a spacer it gives up is not carried on, so the next page starts
    /// past it.
    private static func nextPage(
        of items: [BarItem], from start: Int, width: CGFloat
    ) -> (items: [BarItem], next: Int)? {
        guard let first = firstItem(of: items, atOrAfter: start) else {
            return nil
        }
        var taken = [items[first]]
        var end = first + 1
        while end < items.count, pageWidth(of: taken + [items[end]]) <= width {
            taken.append(items[end])
            end += 1
        }
        // The spacers a page gives up at its end are dropped, and not carried on to the page after it.
        var kept = taken
        var next = end
        while let last = kept.last, isSpacer(last) {
            kept.removeLast()
            next -= 1
        }
        return (kept, next)
    }

    /// The index of the first item at or after `start` that is not a spacer, the one a page starts with, or
    /// nil when only spacers are left, which ends the cutting.
    private static func firstItem(of items: [BarItem], atOrAfter start: Int) -> Int? {
        var index = start
        while index < items.count, isSpacer(items[index]) {
            index += 1
        }
        return index < items.count ? index : nil
    }

    /// The More a page ends with: a plain item of the spacer kind, so the layout gives it the width of a
    /// button, with the page it opens named in its title, 1-based, so a cell reused for another page is not
    /// equal to the item it showed before and its views are built again.
    private static func more(page: Int, of count: Int) -> BarItem {
        BarItem(
            id: moreID, kind: .spacer, title: "More buttons, page \(page) of \(count)", symbol: nil,
            width: .fixed(compactWidth))
    }
}
