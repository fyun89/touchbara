/// The outcome of adding a builder button. Both results carry the id the button was given.
public enum ButtonAddOutcome: Equatable, Sendable {
    /// The button is on the shown group, in the Show place.
    case shown(id: String)
    /// The bar had no room, so the button waits in Hidden, and the bar does not change.
    case hidden(id: String)
    /// The item is not a button the builder may change, so nothing was added.
    case notEditable
    /// The button was not added, and the refusal says why: a locked app tab takes no button (`appTabLocked`), so
    /// nothing reaches the draft or Hidden.
    case refused(EditRefusal)
}

/// Adding, changing and deleting the builder's own buttons in the draft. An edit
/// reaches every user-built copy of an id, on every group and in Hidden, and never a built-in or an item the
/// builder may not change.
extension EditSession {
    /// Adds a builder button after `selected` on the shown group, or at the end when `selected` is not one of
    /// its items. The button's id is free across every group and Hidden. When the bar has no room for it, the
    /// button goes to Hidden.
    @discardableResult
    public mutating func addButton(_ item: BarItem, after selected: String?, width: ButtonWidth)
        -> ButtonAddOutcome
    {
        // A locked app tab takes no button. The refusal is checked first, so the hidden path below never runs for it.
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        guard ButtonEditability.isEditable(item) else { return .notEditable }
        let id = freeButtonID(base: item.id)
        let placed = BarItem(
            id: id, kind: item.kind, title: item.title, symbol: item.symbol, symbolColor: item.symbolColor,
            image: item.image, width: width.width(for: item), worksIn: item.worksIn)
        if case .applied = insert(placed, at: insertionIndex(after: selected)) {
            return .shown(id: id)
        }
        EditRules.keep(placed, in: &resultingConfig)
        return .hidden(id: id)
    }

    /// The id a new builder button takes from `base`: `base` itself, or the first of `base-2`, `base-3` and so on that
    /// no item holds, in every group and in Hidden. The draft names a picked picture for this same id,
    /// so a button and its picture always carry one id.
    public func freeButtonID(base: String) -> String {
        ButtonIdentity.freeID(base: base, taken: Set(resultingConfig.allItems.map(\.id)))
    }

    /// Changes every user-built copy of `id` to `item`, each copy keeping its place in its group or in
    /// Hidden. The id stays `id`. The copies are refitted to the new title and icon only when every copy has
    /// the width the builder gives it, and no group with a copy would stop drawing an item it draws now.
    /// Otherwise they keep their widths.
    @discardableResult
    public mutating func replaceButton(_ id: String, with item: BarItem, width: ButtonWidth) -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        let copies = editableCopies(of: id)
        guard !copies.isEmpty else { return .refused(.unknownItem) }
        let refit: ItemWidth? = copies.allSatisfy { width.isBuilderWidth($0) } ? width.width(for: item) : nil
        var next = replacingCopies(of: id, with: item, width: refit)
        if refit != nil, !keepsDrawnItems(next) {
            next = replacingCopies(of: id, with: item, width: nil)
        }
        resultingConfig = next
        return .applied
    }

    /// Deletes every user-built copy of `id` from every group and from Hidden. Nothing else is removed. A
    /// delete with no user-built copy of `id` is refused.
    @discardableResult
    public mutating func deleteButton(_ id: String) -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        guard !editableCopies(of: id).isEmpty else { return .refused(.unknownItem) }
        var next = resultingConfig
        for group in next.groups.map(\.id) {
            let groupItems = next.items(for: group) ?? []
            next.setItems(groupItems.filter { !isEditableCopy($0, of: id) }, for: group)
        }
        next.unused.removeAll { isEditableCopy($0, of: id) }
        resultingConfig = next
        return .applied
    }

    /// The index of the place after `selected` on the shown group, or the end when `selected` is not one of
    /// its items.
    func insertionIndex(after selected: String?) -> Int {
        guard let selected, let index = items.firstIndex(where: { $0.id == selected }) else {
            return items.count
        }
        return index + 1
    }

    /// Every user-built copy of `id`, on any group or in Hidden.
    private func editableCopies(of id: String) -> [BarItem] {
        resultingConfig.allItems.filter { isEditableCopy($0, of: id) }
    }

    private func isEditableCopy(_ item: BarItem, of id: String) -> Bool {
        item.id == id && ButtonEditability.isEditable(item)
    }

    /// The config with every user-built copy of `id` rewritten as `item` under `id`, at `width` when one is
    /// given, or at the copy's own width. Each copy keeps its place, and an item that is not a copy is left
    /// as it is.
    private func replacingCopies(of id: String, with item: BarItem, width: ItemWidth?) -> ConfigDocument {
        var next = resultingConfig
        for group in next.groups.map(\.id) {
            let groupItems = next.items(for: group) ?? []
            next.setItems(groupItems.map { rewritten($0, id: id, with: item, width: width) }, for: group)
        }
        next.unused = next.unused.map { rewritten($0, id: id, with: item, width: width) }
        return next
    }

    private func rewritten(_ copy: BarItem, id: String, with item: BarItem, width: ItemWidth?) -> BarItem {
        guard isEditableCopy(copy, of: id) else { return copy }
        return BarItem(
            id: id, kind: item.kind, title: item.title, symbol: item.symbol, symbolColor: item.symbolColor,
            image: item.image, width: width ?? copy.explicitWidth, worksIn: item.worksIn)
    }

    /// True when, in every group, `candidate` draws every item this draft draws now. The layout is
    /// the one the fit checks use, with the group switch and the pin counted where the bar draws them. Each group
    /// is laid out as itself, so a copy of an app is judged by its own drawn row.
    private func keepsDrawnItems(_ candidate: ConfigDocument) -> Bool {
        resultingConfig.groups.allSatisfy { group in
            let before = resultingConfig.items(for: group.id) ?? []
            let after = candidate.items(for: group.id) ?? []
            return drawnIDs(before, group: group.id).isSubset(of: drawnIDs(after, group: group.id))
        }
    }
}
