import CoreGraphics

/// Places one group's items in a bar of a given width. Pure: no AppKit.
///
/// The group switch and the pin button are not items. Together they are the right-end block, `[pin][gap][switch]`,
/// which sits at the right end, after the items: the switch keeps index `items.count` and the pin takes index
/// `items.count + 1`, whatever items are dropped. Neither part of the block is ever dropped. Pass `switchWidth` nil
/// when there is no switch, and `pinWidth` nil when there is no pin, which is the case with one group: with both nil
/// there is no block, and the bar holds its items only. Items are packed from the left at their preferred widths.
/// When the row is too wide, flexible items shrink in proportion to the room each has above its minimum. When even the
/// minimums do not fit, items are dropped from the end, one at a time. If the block alone is wider than the room
/// between the insets, it starts at x 0 and overflows.
///
/// `edgeInset` keeps the row that far from the left and right ends of the bar, and `gap` separates each placed thing,
/// an item, the pin or the switch, from the next one. Both default to 0, which packs the row against the edges.
public enum LayoutEngine {
    /// The placements of one group's items in the bar, with the right-end block, the pin and the switch, after them.
    public static func layout(
        _ items: [BarItem], width: CGFloat, gap: CGFloat = 0, edgeInset: CGFloat = 0,
        switchWidth: CGFloat? = ItemDefaults.groupSwitchWidth, pinWidth: CGFloat? = nil
    ) -> LayoutResult {
        let room = width - 2 * edgeInset
        var kept = Array(items.indices)
        var dropped = 0
        while !kept.isEmpty {
            let least = minimumSpan(
                of: kept, in: items, gap: gap, switchWidth: switchWidth, pinWidth: pinWidth)
            // Items go from the end while the least span is more than the room, and stop as soon as it fits.
            guard least > room else { break }
            kept.removeLast()
            dropped += 1
        }
        let taken = reservedSpan(count: kept.count, gap: gap, switchWidth: switchWidth, pinWidth: pinWidth)
        let itemRoom = room - taken
        let widths = fittedWidths(of: kept, in: items, available: itemRoom)
        var placements: [Placement] = []
        var x = edgeInset
        for (index, itemWidth) in zip(kept, widths) {
            placements.append(Placement(index: index, x: x, width: itemWidth))
            x += itemWidth + gap
        }
        placements += rightEndPlacements(
            itemCount: items.count, width: width, edgeInset: edgeInset, gap: gap, switchWidth: switchWidth,
            pinWidth: pinWidth)
        return LayoutResult(placements: placements, dropped: dropped)
    }

    /// The least room the indices can take: their minimum widths, then the right-end block and the gaps.
    private static func minimumSpan(
        of indices: [Int], in items: [BarItem], gap: CGFloat, switchWidth: CGFloat?, pinWidth: CGFloat?
    ) -> CGFloat {
        indices.reduce(0) { $0 + items[$1].width.minimum }
            + reservedSpan(count: indices.count, gap: gap, switchWidth: switchWidth, pinWidth: pinWidth)
    }

    /// The room the right-end block and the gaps take beside `count` kept items. Every placed thing, an item, the pin
    /// or the switch, is separated from the next one by one gap, so the gaps are one fewer than the placed things, and
    /// the block counts as the parts it is made of, the pin and the switch.
    private static func reservedSpan(
        count: Int, gap: CGFloat, switchWidth: CGFloat?, pinWidth: CGFloat?
    ) -> CGFloat {
        let placed = count + (switchWidth == nil ? 0 : 1) + (pinWidth == nil ? 0 : 1)
        return (switchWidth ?? 0) + (pinWidth ?? 0) + CGFloat(max(0, placed - 1)) * gap
    }

    /// The placements of the right-end block, the pin button and the group switch, after the items.
    ///
    /// The block is `[pin][gap][switch]`: the pin, the switch and the one gap between them, or the one part alone when
    /// only the pin or only the switch is drawn. It is right aligned, so it ends at `width - edgeInset`, and when it is
    /// wider than the room between the insets it starts at x 0 and overflows, which is the rule a switch alone follows.
    /// Inside the block the pin starts at the block's x and the switch follows it after one gap, so a switch alone sits
    /// where it sits today. The pin keeps index `itemCount + 1`, even when there is no switch.
    private static func rightEndPlacements(
        itemCount: Int, width: CGFloat, edgeInset: CGFloat, gap: CGFloat, switchWidth: CGFloat?,
        pinWidth: CGFloat?
    ) -> [Placement] {
        let room = width - 2 * edgeInset
        let block = blockWidth(switchWidth: switchWidth, pinWidth: pinWidth, gap: gap)
        var x = block <= room ? width - edgeInset - block : 0
        var placements: [Placement] = []
        if let pinWidth {
            placements.append(Placement(index: itemCount + 1, x: x, width: pinWidth))
            x += pinWidth + gap
        }
        if let switchWidth {
            placements.append(Placement(index: itemCount, x: x, width: switchWidth))
        }
        return placements
    }

    /// The width the right-end block takes: the pin, the switch, and the one gap between them when there are both.
    private static func blockWidth(switchWidth: CGFloat?, pinWidth: CGFloat?, gap: CGFloat) -> CGFloat {
        let parts = (switchWidth ?? 0) + (pinWidth ?? 0)
        return switchWidth != nil && pinWidth != nil ? parts + gap : parts
    }

    /// Widths for the kept items so that they fill `available`, shrinking flexible items when needed.
    /// The caller has already made sure that the minimums fit, so the room is always enough.
    private static func fittedWidths(of indices: [Int], in items: [BarItem], available: CGFloat) -> [CGFloat]
    {
        let preferred = indices.map { items[$0].width.preferred }
        let deficit = preferred.reduce(0, +) - available
        guard deficit > 0 else { return preferred }
        let room = zip(indices, preferred).map { index, preferredWidth in
            max(0, preferredWidth - items[index].width.minimum)
        }
        let totalRoom = room.reduce(0, +)
        guard totalRoom > 0 else { return preferred }
        return zip(preferred, room).map { preferredWidth, roomWidth in
            preferredWidth - deficit * roomWidth / totalRoom
        }
    }
}
