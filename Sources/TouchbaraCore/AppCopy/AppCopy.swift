import CoreGraphics

/// What Edit Bar does with an app's built-in view when the user copies it into a group: the items the copy
/// stores, the pixels it draws of it, its name and its symbol, the tiles it still offers, and the rule that
/// marks a placed preset button. Pure rules and no state, since every answer follows from a preset, from the
/// groups a file holds and from the items a group stores, so a copy made at a width draws, at that width,
/// what its app's built-in view draws there, the More aside.
///
/// The copy is an ordinary group that carries the bundle id of its app in `BarGroup.app`, and that mark alone
/// makes a group the copy of that app: a group named like an app that carries no app, and a group
/// that carries another app, are never opened as one. Only copying a built-in view sets the mark.
///
/// A copy stores the preset items the app's view would show at the width it was made for, the More of a paged
/// view left out, spacers included and trailing spacers trimmed, so a button that is not switched on in the
/// built-in view is not switched on by copying and a copy never holds an app command item. The
/// stored items stay full, and `drawn(of:width:)` is the one function that says what the bar draws: a copy is
/// compact wherever the app's built-in view is compact at that width, and otherwise it draws its own row from
/// the same `AppViewFit.row` the app's view takes its pixels from, full when its own items fit there and
/// compact when they do not. A copy never draws labels where its app's view draws icons, and the labels come
/// back on a bar wide enough for them.
public enum AppCopy {
    /// The preset of the app a group is a copy of, or nil when the group carries no app or an app no preset
    /// belongs to. Only an app with a built-in view has one, since a copy is only a view of it.
    ///
    /// - Parameter group: the group to read.
    /// - Returns: the preset of `group.app`, or nil.
    public static func preset(of group: BarGroup) -> AppPreset? {
        AppPresets.preset(for: group.app)
    }

    /// The copy Edit Bar opens for `bundleID`: the group that carries that app, which is the group whose id
    /// the app saved when it carried one, and the first in file order otherwise. The `app` mark is the only
    /// thing that makes a group a copy of an app, so a group of the same name with no app, a
    /// group that carries another app and a pick that names no group are all no copy.
    ///
    /// - Parameters:
    ///   - bundleID: the bundle id of the app whose copy is looked for.
    ///   - groups: the groups of the file, in file order.
    ///   - picked: the saved view id of the app, the raw id of the group Edit Bar last opened for it, or nil.
    /// - Returns: the picked group when it carries `bundleID`, else the first group in file order that does,
    ///   else nil when no group carries the app.
    public static func find(for bundleID: String, in groups: [BarGroup], picked: String?) -> BarGroup? {
        let carriers = groups.filter { $0.app == bundleID }
        if let picked, let chosen = carriers.first(where: { $0.id.rawValue == picked }) {
            return chosen
        }
        return carriers.first
    }

    /// The name a new copy of `preset` takes: the name of the app, with the first free number when a group
    /// already uses it, so the copies of one app are "Chrome", "Chrome 2" and "Chrome 3". A name is read the
    /// way `GroupNaming.freshName(in:base:)` reads one, so case and edge spaces do not free a name.
    ///
    /// - Parameters:
    ///   - preset: the app the copy is of, whose name it takes.
    ///   - groups: the groups the name has to avoid, the groups of the file.
    /// - Returns: the name of the copy.
    public static func name(for preset: AppPreset, in groups: [BarGroup]) -> String {
        GroupNaming.freshName(in: groups, base: preset.name)
    }

    /// The symbol a copy of `preset` is marked with, the symbol of its app, so the four built-in views are
    /// told apart on the bar. An app with no symbol of its own gets no invented one and keeps the default
    /// symbol of a group.
    ///
    /// - Parameter preset: the app the copy is of.
    /// - Returns: the symbol of that app, or `BarGroup.defaultSymbol` for an app with no symbol of its own.
    public static func symbol(for preset: AppPreset) -> String {
        appSymbols[preset.bundleID] ?? BarGroup.defaultSymbol
    }

    /// The items a new copy of `preset` holds at `width`: the preset items the app's own view shows at that
    /// width without its More, in preset order, with the spacers at the end of them trimmed.
    ///
    /// Every kept item is the preset's own item, titles and widths as in the preset and never the compact
    /// form of it, so a wider bar shows the labels again. A full or compact view shows every
    /// preset item, and a paged one shows its first page, which is what makes a button the built-in view
    /// does not switch on no button of the copy either. A preset holds press buttons and spacers
    /// only, so a copy never holds an app command item.
    ///
    /// - Parameters:
    ///   - preset: the app whose built-in view is copied.
    ///   - width: the width of the bar the view is read at, which a copy is usually made for.
    /// - Returns: the preset items the view shows, spacers included, without the More and without the
    ///   trailing spacers, in preset order.
    public static func fittedItems(of preset: AppPreset, width: CGFloat) -> [BarItem] {
        let shown = AppViewFit.fit(preset.items, keptTitles: preset.keptTitles, width: width, page: 0)
        let shownIDs = Set(shown.items.filter { $0.id != AppViewFit.moreID }.map(\.id))
        let kept = preset.items.filter { shownIDs.contains($0.id) }
        return trimmingTrailingSpacers(from: kept)
    }

    /// The tiles a copy of `preset` still offers to Edit Bar: the buttons of the preset whose id is not on
    /// `placed`, in preset order. A spacer is a gap of the built-in view and never a tile of its own,
    /// so a spacer is never offered, and a button that is already on the copy is not offered again.
    ///
    /// - Parameters:
    ///   - preset: the app the copy is of, whose buttons are offered.
    ///   - placed: the items already on the copy, whose ids are taken.
    /// - Returns: the preset buttons left to place, in preset order and never a spacer.
    public static func leftovers(of preset: AppPreset, placed: [BarItem]) -> [BarItem] {
        let taken = Set(placed.map(\.id))
        return preset.items.filter { !isSpacer($0) && !taken.contains($0.id) }
    }

    /// What the bar draws of `group` at `width`: the stored items unchanged when the group is no copy, since
    /// only a built-in view is compacted, and otherwise the copy's own row. A copy is compact wherever the
    /// app's built-in view is compact at `width`, and there the copy's items are shown as icons alone, which
    /// is what keeps a copy of two buttons on a narrow bar icons only. Where the built-in view is full the
    /// copy draws its own row at `width`: full when its own items fit there, compact when they do not. So a
    /// copy never draws labels where its app's view draws icons, and the labels come back on a wider bar.
    /// The bar and the fit checks read the one row of `AppViewFit.row`.
    ///
    /// - Parameters:
    ///   - group: the group the bar draws.
    ///   - width: the width of the bar.
    /// - Returns: the row the bar draws, full or compact, never a page and never a More.
    public static func drawn(of group: BarGroup, width: CGFloat) -> AppViewFit.Row {
        guard let preset = preset(of: group) else {
            return AppViewFit.Row(items: group.items, isCompact: false)
        }
        let view = AppViewFit.row(of: preset.items, keptTitles: preset.keptTitles, width: width)
        let own = AppViewFit.row(of: group.items, keptTitles: preset.keptTitles, width: width)
        guard view.isCompact else { return own }
        // A width of 0 never fits, so this is the compact row of the copy's own items.
        return AppViewFit.row(of: group.items, keptTitles: preset.keptTitles, width: 0)
    }

    /// True when `item` is a preset button on the bar: a keystroke or a typed word whose id is the id of a
    /// button some preset holds, in any group. An app command button is never one, since such a button acts
    /// on its app from anywhere by its own design, and neither is a spacer, a custom id or another
    /// kind of item.
    ///
    /// - Parameter item: the item to read.
    /// - Returns: true when the item is a button of a preset, false for every other item.
    public static func isPresetButton(_ item: BarItem) -> Bool {
        entry(of: item) != nil
    }

    /// The help of the preset buttons among `items` and nothing else, by item id: a preset button on a bar
    /// takes the tooltip and the accessible name of its preset in any group, while a custom item
    /// keeps the help of its own and a button no preset holds has none of a preset.
    ///
    /// - Parameter items: the items to read, from any group.
    /// - Returns: the help of every preset button among `items`, keyed by item id.
    public static func help(for items: [BarItem]) -> [String: String] {
        var tooltips: [String: String] = [:]
        for item in items {
            if let text = entry(of: item)?.help, text.isEmpty == false {
                tooltips[item.id] = text
            }
        }
        return tooltips
    }

    /// The ids of the preset buttons among `items` that keep their title, which are the buttons that type a
    /// word: such a button keeps its word when labels are off or the row is compact, since a word a button
    /// types is the one thing an icon cannot say.
    ///
    /// - Parameter items: the items to read, from any group.
    /// - Returns: the ids of the preset buttons among `items` whose preset entry keeps its title.
    public static func keptTitles(for items: [BarItem]) -> Set<String> {
        Set(items.filter { entry(of: $0)?.keepsTitle == true }.map(\.id))
    }

    /// The app a preset button presses for: the bundle id of the preset that holds the item's button, which
    /// is how a copy's app buttons work only while their app is in front. Every item that is no
    /// preset button has no press target, an app command button included, since such a button acts on its
    /// app from anywhere by its own design.
    ///
    /// - Parameter item: the item to read.
    /// - Returns: the bundle id of the preset the item's button belongs to, or nil.
    public static func pressTarget(for item: BarItem) -> String? {
        guard entry(of: item) != nil else { return nil }
        guard let preset = AppPresets.preset(holdingButton: item.id) else {
            preconditionFailure("AppCopy called \(item.id) a preset button, but no preset holds it")
        }
        return preset.bundleID
    }

    /// The symbol of each built-in app, by bundle id, the symbol its copies are marked with. An app not
    /// listed here has no symbol of its own and keeps `BarGroup.defaultSymbol`.
    private static let appSymbols: [String: String] = [
        "com.google.Chrome": "globe",
        "com.apple.Safari": "safari",
        "dev.herdr.app": "terminal",
        "com.superlogical.rex": "rectangle.3.group"
    ]

    /// The entry of the preset button `item` presses, or nil when `item` is no preset button: only a
    /// keystroke and a typed word of a preset are buttons of one, so an app command button that carries the
    /// id of a preset button is no preset button, and neither is a spacer or an id no preset holds.
    private static func entry(of item: BarItem) -> AppPresetButton? {
        guard isKeyPress(item) else { return nil }
        return AppPresets.button(id: item.id)
    }

    /// True when `item` is a button that presses a key or types a word, the two kinds a preset button has.
    /// Every other kind, and every other action of a button, is no preset button.
    private static func isKeyPress(_ item: BarItem) -> Bool {
        switch item.kind {
        case .button(.keystroke), .button(.typeText):
            return true
        case .button, .toggle, .slider, .spacer:
            return false
        }
    }

    /// True when `item` is a spacer, the one kind that is a gap of the built-in view and never a tile.
    private static func isSpacer(_ item: BarItem) -> Bool {
        if case .spacer = item.kind {
            return true
        }
        return false
    }

    /// `items` without the spacers at their end, since a row of gaps at its end is not shown and a copy made
    /// from that row does not carry them.
    private static func trimmingTrailingSpacers(from items: [BarItem]) -> [BarItem] {
        var kept = items
        while let last = kept.last, isSpacer(last) {
            kept.removeLast()
        }
        return kept
    }
}
