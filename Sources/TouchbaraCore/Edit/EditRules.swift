/// The rules the edit session and its inventory share. Pure.
enum EditRules {
    /// True when `item` has the identity of `definition`: the same id, kind, title, symbol, symbol colour, image and
    /// Works in list. A changed colour, picture or list makes another item, as a changed title does. The width
    /// is not compared.
    private static func isSameDefinition(_ item: BarItem, _ definition: BarItem) -> Bool {
        item.id == definition.id && item.kind == definition.kind && item.title == definition.title
            && item.symbol == definition.symbol && item.symbolColor == definition.symbolColor
            && item.image == definition.image && item.worksIn == definition.worksIn
    }

    /// True when `a` and `b` are the same item for the edit rules. Equal items are the same. A built-in matches its
    /// definition at any width, because a width does not change which built-in an item is, so two items that are the
    /// same built-in are the same item. Any other items are the same only when they are equal, so a custom item at
    /// another width is a different item.
    static func isSameItem(_ a: BarItem, _ b: BarItem) -> Bool {
        a == b || (isBuiltIn(a) && isSameDefinition(b, a))
    }

    /// True when `items` holds an app command button for the same button as `item`, whatever the id or width of that
    /// copy. Two copies of one app command in a group would share its preset id on the bar, so the popup offers no
    /// second copy to a group that holds one.
    static func holdsAppCommand(_ item: BarItem, in items: [BarItem]) -> Bool {
        guard let button = AppCommandPresentation.button(of: item) else { return false }
        return items.contains { AppCommandPresentation.button(of: $0) == button }
    }

    /// Whether a removed item is kept in `unused`, so that it can come back later. Spacers are never kept. A built-in
    /// removed from the group is never kept in `unused`, whatever its width, because the inventory offers the
    /// built-ins, so a hand-set width is lost. Any other item, a switch button included, is not kept when the
    /// same item stays on another group of the config.
    static func isKept(_ removed: BarItem, from layer: GroupID, in config: ConfigDocument) -> Bool {
        if removed.kind == .spacer || isBuiltIn(removed) {
            return false
        }
        return !config.items(outside: layer).contains { isSameItem($0, removed) }
    }

    /// True when the item is one of `builtIns`, at any width: an unchanged default that the inventory offers.
    static func isBuiltIn(_ item: BarItem) -> Bool {
        builtIns.contains { isSameDefinition(item, $0) }
    }

    /// The prebuilt items the inventory can offer: the items of every prebuilt group.
    static var builtIns: [BarItem] {
        PrebuiltGroups.all.flatMap(\.items)
    }

    /// Adds `item` to `unused`, unless the same item is already there.
    static func keep(_ item: BarItem, in config: inout ConfigDocument) {
        guard !config.unused.contains(where: { isSameItem($0, item) }) else {
            return
        }
        config.unused.append(item)
    }
}
