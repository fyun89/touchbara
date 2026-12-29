import CoreGraphics

/// The swap of the edit draft: a tile of the popup takes the place of a drawn item of the shown group.
///
/// A swap has no glide. The shown group's items become the old ones with the tile at the index of the item it
/// replaced, so the tile list rebuilds and the item it replaced shows in its list order. The item it replaced goes
/// to the tile list by the keep rule a removal uses (`EditRules.isKept`), and every copy of the tile leaves
/// `unused`, as on an insert.
///
/// A place a tile may take is a drawn item of the shown group that the bar draws as a button. A spacer and a group
/// switch button are never a place, and neither are a gap, an edge, the right-end block (the group switch and the
/// pin), or an item the bar drops. A swap hides no item the bar draws now but the one it replaces, and the tile
/// itself stays drawn, so a tile wider than the room beside the replaced item is refused as a full bar, as an
/// insert is.
extension EditSession {
    /// The id of the drawn item of the shown group whose place covers `x`, or nil. A place covers `x` from its own
    /// x up to but not including its end, `placement.x <= x < placement.x + placement.width`, in the layout of this
    /// session's bar width.
    ///
    /// The answer is nil for a gap, for an edge, for the right-end block (the group switch and the pin are placements
    /// with an index at or past the last item, not items), for a spacer, for a group switch button
    /// (`ItemKind.button(.switchGroup(_))`), and for an item the bar drops, which has no place at all.
    ///
    /// - Parameters:
    ///   - x: the point of the bar a drop landed on.
    public func swapTargetID(atX x: CGFloat) -> String? {
        let current = items
        return layout(current).placements.compactMap { placement in
            Self.targetID(placement, in: current, atX: x)
        }.first
    }

    /// Replaces the item `id` of the shown group with `item`, at the index `id` holds. Every copy of `item` in
    /// `unused` leaves it, since the item is on the group now, and the item the tile replaces is kept there by
    /// `EditRules.isKept` when the rule says so. A tile equal to the item it replaces leaves the draft as
    /// it was, since nothing leaves the group and nothing goes to `unused`. An id another item of the group
    /// already uses takes the next free `-N` suffix, as on an insert. A refusal leaves the draft untouched.
    ///
    /// - Parameters:
    ///   - id: the id of the drawn item the tile takes the place of.
    ///   - item: the tile the popup offers, which the shown group does not hold yet.
    /// - Returns: `.applied` with the new items of the shown group; `.refused(.unknownItem)` when no item of the shown
    ///   group has that id, and when the item with that id is a spacer or a group switch button, since neither is a
    ///   place a tile takes; `.refused(.appCommandAlreadyPlaced)` when another item of the group holds the same app
    ///   command; and `.refused(.barFull)` when the swap would hide an item the bar draws now but the replaced one, or
    ///   when the tile itself would not be drawn.
    @discardableResult
    public mutating func swap(_ id: String, with item: BarItem) -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        let current = items
        guard let index = current.firstIndex(where: { $0.id == id }) else { return .refused(.unknownItem) }
        guard Self.isSwappable(current[index]) else { return .refused(.unknownItem) }
        let replaced = current[index]
        var others = current
        others.remove(at: index)
        guard !EditRules.holdsAppCommand(item, in: others) else { return .refused(.appCommandAlreadyPlaced) }
        let placed = Self.uniqueID(for: item, avoiding: others)
        var next = current
        next[index] = placed
        guard swapFits(next, replacing: replaced, placing: placed) else { return .refused(.barFull) }
        resultingConfig.setItems(next, for: layer)
        resultingConfig.unused.removeAll { EditRules.isSameItem($0, item) }
        if !EditRules.isSameItem(placed, replaced) { keepReplaced(replaced) }
        return .applied
    }

    /// The id of the item `placement` gives, or nil when it is not an item a tile may take its place: the right-end
    /// block, an item the bar drops, a spacer and a group switch button answer nothing.
    ///
    /// - Parameters:
    ///   - placement: one placement of the layout, an item or a part of the right-end block.
    ///   - items: the items of the shown group as they are now.
    ///   - x: the point of the bar a drop landed on.
    private static func targetID(_ placement: Placement, in items: [BarItem], atX x: CGFloat) -> String? {
        // The group switch and the pin keep an index at or past the last item, so they are not items.
        guard placement.index < items.count, Self.covers(placement, x: x) else { return nil }
        let item = items[placement.index]
        return Self.isSwappable(item) ? item.id : nil
    }

    /// True when `placement` covers `x`, from its own x up to but not including its end. A point in a gap, at an edge
    /// or past the last place is covered by no placement.
    ///
    /// - Parameters:
    ///   - placement: one placement of the layout.
    ///   - x: the point of the bar a drop landed on.
    private static func covers(_ placement: Placement, x: CGFloat) -> Bool {
        x >= placement.x && x < placement.x + placement.width
    }

    /// True when a tile may take the place of `item`: the item is a button the bar draws, so it is neither a spacer,
    /// which draws nothing, nor a group switch button. A switch button is an ordinary item of its group, but the bar
    /// never offers it as a place a tile may take, the way it never offers the group switch of the right-end block.
    ///
    /// - Parameters:
    ///   - item: an item of the shown group.
    private static func isSwappable(_ item: BarItem) -> Bool {
        switch item.kind {
        case .spacer, .button(.switchGroup(_)):
            return false
        case .button, .toggle, .slider:
            return true
        }
    }

    /// True when the swap of `replaced` for `placed` hides no item the bar draws now but the replaced one, and the
    /// placed item is drawn. `EditSession.fits` cannot be reused as it is, since it asks that the replaced item stays
    /// drawn, which a swap by design takes away. The ids of the items drawn now are compared, not their count, so a
    /// swap that hides another item than the one it replaces is refused.
    ///
    /// - Parameters:
    ///   - next: the items of the shown group the swap would make.
    ///   - replaced: the item of the shown group the tile takes the place of.
    ///   - placed: the item the tile takes, with the id the shown group gives it.
    private func swapFits(_ next: [BarItem], replacing replaced: BarItem, placing placed: BarItem) -> Bool {
        let drawnNow = drawnIDs(items).subtracting([replaced.id])
        let drawnAfter = drawnIDs(next)
        return drawnNow.isSubset(of: drawnAfter) && drawnAfter.contains(placed.id)
    }

    /// Keeps the item a swap replaced in `unused`, by the rule a removal uses. The check reads the config with the new
    /// items set and the tile already taken off the list, so an item another group holds stays out of `unused`.
    ///
    /// - Parameters:
    ///   - replaced: the item of the shown group the tile took the place of.
    private mutating func keepReplaced(_ replaced: BarItem) {
        guard EditRules.isKept(replaced, from: layer, in: resultingConfig) else { return }
        EditRules.keep(replaced, in: &resultingConfig)
    }
}
