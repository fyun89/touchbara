/// What the edit popup offers for one group. Pure. In order: the three spacer entries, then the buttons of the copy's
/// app that the copy does not hold (`AppCopy.leftovers`, on a copy only), then the items of the other groups, the
/// unused items and the built-in definitions. A built-in is offered even when a stored item has its id. An item that
/// is the same as one on the shown group is left out (`EditRules.isSameItem`), and so is an app command whose button
/// the shown group already holds, at any id or width (`EditRules.holdsAppCommand`). Identical copies are offered
/// once, and stored spacers are never offered: only the three spacer entries are. The tiles of the app in front come
/// last.
enum EditInventory {
    /// The offers for `layer`, then `appCommands`, the tiles of the app in front. A tile whose button the shown group
    /// already holds is left out, and so is a tile whose id the shown group or an offer above already holds, so one id
    /// never appears twice in the popup and the popup never offers a second copy of a button the shown group holds.
    /// The leftovers of a copy come right after the spacers, so an offer with one of their ids is left out of the rest
    /// and the leftover is the one offered.
    static func offers(
        in config: ConfigDocument, on layer: GroupID, appCommands: [BarItem] = []
    ) -> [BarItem] {
        let shown = config.items(for: layer) ?? []
        let leftovers = copyLeftovers(in: config, on: layer, shown: shown)
        let leftoverIDs = Set(leftovers.map(\.id))
        let candidates = (config.items(outside: layer) + config.unused + EditRules.builtIns).filter { item in
            item.kind != .spacer && !leftoverIDs.contains(item.id)
                && !shown.contains { EditRules.isSameItem($0, item) }
                && !EditRules.holdsAppCommand(item, in: shown)
        }
        let base = spacerEntries + leftovers + uniques(candidates)
        var takenIDs = Set(shown.map(\.id) + base.map(\.id))
        let tiles = appCommands.filter { tile in
            !EditRules.holdsAppCommand(tile, in: shown) && takenIDs.insert(tile.id).inserted
        }
        return base + tiles
    }

    /// The buttons of the app `layer` is a copy of that the copy does not hold, in preset order and never a spacer.
    /// A group that is no copy, one with no app or one whose app no preset belongs to, has none, so its offers stay
    /// what they were.
    private static func copyLeftovers(
        in config: ConfigDocument, on layer: GroupID, shown: [BarItem]
    ) -> [BarItem] {
        let shownGroup = config.groups.first { $0.id == layer }
        guard let shownGroup, let preset = AppCopy.preset(of: shownGroup) else { return [] }
        return AppCopy.leftovers(of: preset, placed: shown)
    }

    /// The three spacer entries, the plain Spacer first. They are always offered, and each gets a unique id when it
    /// is inserted.
    private static let spacerEntries: [BarItem] = SpacerVariant.allCases.map { spacerEntry($0) }

    /// The entry for one spacer variant. The plain Spacer stays Auto, so it is saved without a width key. The
    /// wide spacers carry their fixed width.
    private static func spacerEntry(_ variant: SpacerVariant) -> BarItem {
        BarItem(id: variant.id, kind: .spacer, width: variant == .spacer ? nil : .fixed(variant.width))
    }

    /// The items with each identical copy after the first removed, in the same order.
    private static func uniques(_ items: [BarItem]) -> [BarItem] {
        items.reduce(into: [BarItem]()) { result, item in
            if !result.contains(where: { EditRules.isSameItem($0, item) }) {
                result.append(item)
            }
        }
    }
}
