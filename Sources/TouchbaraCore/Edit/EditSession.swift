import CoreGraphics
import Foundation

/// Why an edit was refused. A refused edit leaves the draft as it was.
public enum EditRefusal: Equatable, Sendable, CaseIterable {
    /// The edit would make the bar drop an item it draws now, or the moved or inserted item would not be drawn.
    case barFull
    /// No item with that id is on the shown group.
    case unknownItem
    /// The index is not a place the item may go, such as a place past the last item.
    case invalidIndex
    /// The group id is not in the config, or the group has no prebuilt version to restore (`reset`).
    case unknownGroup
    /// The group already holds a copy of this app command button, and a group keeps one copy of each. The insert is
    /// refused and the group does not change.
    case appCommandAlreadyPlaced
    /// The app tab's copy is unchanged on a full list, so an edit of it has no room to be saved. The edit is refused
    /// and the draft does not change.
    case appTabLocked
}

/// The result of one edit.
public enum EditOutcome: Equatable, Sendable {
    case applied
    case refused(EditRefusal)
}

/// An in-memory draft of the groups and the unused items. Nothing is written until the draft is saved.
///
/// The group switch and the pin button are not items of a group. The layout draws them at the right end when the
/// config has two or more groups, or one group and a session that reserves the app switch. Neither can be offered,
/// removed or moved, and every fit check of the session counts them. A removed item is kept in `unused` when
/// `EditRules.isKept` says so: custom and changed items, switch buttons included. Spacers and built-ins are never
/// kept.
public struct EditSession: Equatable, Sendable {
    /// The config as it was read when the session started. Edits are compared with it.
    public private(set) var original: ConfigDocument
    /// The draft: the groups (an app tab's copy among them), the unused items, and the original height and appearance.
    /// A save writes `documentToSave`, which may leave the copy out.
    public internal(set) var resultingConfig: ConfigDocument
    /// The group the popup shows.
    public internal(set) var layer: GroupID
    /// The width of the bar that the drop rules are checked against.
    public private(set) var barWidth: CGFloat
    /// The width of the pin button the bar draws, or nil when it draws none. Every fit check of the session counts it,
    /// beside the group switch, which the bar draws with two or more groups or when `reservesAppSwitch` is true.
    public private(set) var pinWidth: CGFloat?
    /// True when an app view is in front as the Edit Bar starts, so the live bar draws the group switch and the pin
    /// even with one group. Fixed for the session: no edit, reset, rebase
    /// or copy changes it.
    public let reservesAppSwitch: Bool
    /// The tiles of the app in front, which the popup offers after the group's own tiles. Fixed for the
    /// session: no edit, reset, rebase or copy changes them.
    public let appCommandOffers: [BarItem]
    /// The app tab the session was opened with, or nil for a session without one. See `EditSession+AppTab`.
    var appTab: AppTab? = nil

    /// Returns nil when `layer` is not a group of `config`. `pinWidth` is the width of the pin button the bar draws,
    /// nil when it draws none. `reservesAppSwitch` makes the session reserve the group switch and the pin on a bar of
    /// one group. A session made without it reserves neither. `appCommandOffers` are the tiles of the app in front,
    /// none by default.
    public init?(
        config: ConfigDocument, layer: GroupID, barWidth: CGFloat, pinWidth: CGFloat? = nil,
        reservesAppSwitch: Bool = false, appCommandOffers: [BarItem] = []
    ) {
        guard config.items(for: layer) != nil else { return nil }
        self.original = config
        self.resultingConfig = config
        self.layer = layer
        self.barWidth = barWidth
        self.pinWidth = pinWidth
        self.reservesAppSwitch = reservesAppSwitch
        self.appCommandOffers = appCommandOffers
    }

    /// True when a save would write something other than the config the session started with: another tab changed,
    /// or the app tab's copy changed (`documentToSave`).
    public var isDirty: Bool {
        documentToSave != original
    }

    /// The items of the shown group in bar order. The group switch is not among them.
    public var items: [BarItem] {
        resultingConfig.items(for: layer) ?? []
    }

    /// The preset of the app the shown group is a copy of, or nil when the shown group is no copy: it carries no
    /// app, or an app no preset belongs to. `resetOrClear` reads it to choose the copy's reset.
    var shownCopyPreset: AppPreset? {
        resultingConfig.groups.first { $0.id == layer }.flatMap(AppCopy.preset(of:))
    }

    /// True when the clear control resets the shown group instead of emptying it: a prebuilt group goes back
    /// to its defaults, and a copy of an app goes back to the view of that app. The title of the
    /// control and what it does both read this one rule, so they cannot disagree.
    var clearResetsShownGroup: Bool {
        PrebuiltGroups.group(layer) != nil || shownCopyPreset != nil
    }

    /// What the popup offers for the shown group: the three spacer entries first, then, on a copy of an app, the
    /// buttons of that app the copy does not hold, and the tiles of the app in front last.
    public var inventory: [BarItem] {
        EditInventory.offers(in: resultingConfig, on: layer, appCommands: appCommandOffers)
    }

    /// How many of the shown group's items the bar drops at this session's width. The count comes from the layout
    /// every fit check uses, so the group switch and the pin are counted exactly where the bar draws them.
    public var droppedCount: Int {
        layout(items).dropped
    }

    /// True when the bar draws the group switch after the last item: with two or more groups, or with one group
    /// when the session reserves the app switch.
    public var drawsGroupSwitch: Bool {
        resultingConfig.groups.count >= 2 || reservesAppSwitch
    }

    /// Where a drop at `x` lands among the items drawn now: the number of drawn items whose middle is left of `x`.
    /// The item `id` (the one being dragged) is not counted. Hidden items are never counted, so they stay at the end.
    public func dropIndex(atX x: CGFloat, excluding id: String? = nil) -> Int {
        let current = items
        return layout(current).placements.reduce(0) { count, placement in
            // Neither the group switch nor the pin has an index among the items, so neither is counted.
            guard placement.index < current.count, current[placement.index].id != id else {
                return count
            }
            return placement.x + placement.width / 2 < x ? count + 1 : count
        }
    }

    /// Shows another group. A group id the config does not have is refused.
    @discardableResult
    public mutating func show(_ target: GroupID) -> EditOutcome {
        guard resultingConfig.items(for: target) != nil else { return .refused(.unknownGroup) }
        layer = target
        return .applied
    }

    /// Sets the width that the drop rules use.
    public mutating func setBarWidth(_ width: CGFloat) {
        barWidth = width
    }

    /// Moves the session onto a file the config owner just wrote, and returns the bytes a save of this
    /// session checks against from now on: the bytes the write left in the file when the session moved, and
    /// `entryData` as given when it did not.
    ///
    /// `entryData` holds the file bytes the session started from, nil when there was no file. When it
    /// differs from `event.previousData`, another hand changed the file since the session started, so the
    /// session is left as it is and a foreign change stays a change. Otherwise the session takes the
    /// document of the write, with the edits it made of the groups and the unused items kept whole and the views
    /// of a group it took away dropped, while `layer` and `barWidth` stay. Nothing moves when the shown group is
    /// not a group of the rebased draft, since the session would have nothing left to show.
    @discardableResult
    public mutating func rebase(onto event: ConfigWriteEvent, entryData: Data?) -> Data? {
        guard entryData == event.previousData else { return entryData }
        var next = self
        next.resultingConfig = rebasedDocument(onto: event.document)
        next.original = event.document
        next.reappendAppTab(edited: appTabGroup)
        guard next.resultingConfig.items(for: next.layer) != nil else { return entryData }
        self = next
        return event.data
    }

    /// Removes the item with `id` from the shown group. The removed item is kept in `unused` when `EditRules.isKept`
    /// says so.
    @discardableResult
    public mutating func remove(_ id: String) -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        let current = items
        guard let index = current.firstIndex(where: { $0.id == id }) else { return .refused(.unknownItem) }
        var remaining = current
        let removed = remaining.remove(at: index)
        resultingConfig.setItems(remaining, for: layer)
        if EditRules.isKept(removed, from: layer, in: resultingConfig) {
            EditRules.keep(removed, in: &resultingConfig)
        }
        return .applied
    }

    /// Moves the item with `id` so that it ends up at `index` among the items. An index past the last place is
    /// refused, and so is a move that would hide an item drawn before, or leave the moved item hidden.
    @discardableResult
    public mutating func move(_ id: String, to index: Int) -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        let current = items
        guard let from = current.firstIndex(where: { $0.id == id }) else { return .refused(.unknownItem) }
        var remaining = current
        let moved = remaining.remove(at: from)
        guard index >= 0, index <= remaining.count else { return .refused(.invalidIndex) }
        remaining.insert(moved, at: index)
        guard fits(remaining, placing: moved.id, before: current) else { return .refused(.barFull) }
        resultingConfig.setItems(remaining, for: layer)
        return .applied
    }

    /// Inserts `item` so that it ends up at `index`, which may be the place after the last item. An insert that
    /// would hide an item drawn before is refused, and so is an app command button the group already holds, since a
    /// group keeps one copy of each. An id that the group already uses gets the next free `-N` suffix. Every copy of
    /// the item in `unused` (`EditRules.isSameItem`) leaves `unused`, since the item is on the group now.
    @discardableResult
    public mutating func insert(_ item: BarItem, at index: Int) -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        let current = items
        guard index >= 0, index <= current.count else { return .refused(.invalidIndex) }
        guard !EditRules.holdsAppCommand(item, in: current) else {
            return .refused(.appCommandAlreadyPlaced)
        }
        let placed = Self.uniqueID(for: item, avoiding: current)
        var next = current
        next.insert(placed, at: index)
        guard fits(next, placing: placed.id, before: current) else { return .refused(.barFull) }
        resultingConfig.setItems(next, for: layer)
        resultingConfig.unused.removeAll { EditRules.isSameItem($0, item) }
        return .applied
    }

    /// Restores the prebuilt items of `group`. The items it held go to `unused` as on removal: custom and changed
    /// items, and switch buttons. Spacers, unchanged built-ins and the group's own prebuilt items do not. Copies of
    /// restored defaults leave `unused`, since they are on the group again. A group the config does not have, or
    /// one with no prebuilt version, is refused.
    @discardableResult
    public mutating func reset(_ group: GroupID) -> EditOutcome {
        guard !refusesEdits(to: group) else { return .refused(.appTabLocked) }
        guard resultingConfig.items(for: group) != nil else { return .refused(.unknownGroup) }
        guard let defaults = PrebuiltGroups.group(group)?.items else { return .refused(.unknownGroup) }
        resetItems(of: group, to: defaults)
        return .applied
    }

    /// The reset that a prebuilt group and a copy of an app share: the items the group holds that `restored` does
    /// not hold go to `unused` when the keep rule keeps them (`moveKeptItems`), the group then holds `restored`, and
    /// every copy of an item of `restored` leaves `unused`, since the item is on the group again. The keep step
    /// reads only the other groups, so keeping one item does not change what it keeps of the next. `isKeepable`
    /// filters the items before the keep rule reads them: a prebuilt reset keeps them all, and a copy leaves out
    /// its unchanged preset buttons, so only the items it holds that are not those can reach `unused`.
    mutating func resetItems(
        of group: GroupID, to restored: [BarItem], keeping isKeepable: (BarItem) -> Bool = { _ in true }
    ) {
        let current = resultingConfig.items(for: group) ?? []
        let notRestored = current.filter { item in !restored.contains { EditRules.isSameItem($0, item) } }
        moveKeptItems(notRestored.filter(isKeepable), of: group)
        resultingConfig.setItems(restored, for: group)
        resultingConfig.unused.removeAll { unused in
            restored.contains { EditRules.isSameItem($0, unused) }
        }
    }

    /// The document of a write with the edits of this session kept: every field takes the value the file
    /// holds, except the groups and the unused items that differ from the ones the session started from,
    /// which stay as the session made them. A list the session left alone takes the file's, so a hand edit
    /// of the file reaches the draft, while a list an edit touched is never put back. The views that name a
    /// group the session started with and the draft no longer holds are dropped, so a pin the write made to
    /// that group does not come back.
    private func rebasedDocument(onto written: ConfigDocument) -> ConfigDocument {
        var merged = written
        if otherGroups != original.groups {
            merged.groups = otherGroups
        }
        if resultingConfig.unused != original.unused {
            merged.unused = resultingConfig.unused
        }
        merged.dropViewReferences(to: removedGroupIDs)
        return merged
    }

    /// The ids of the groups the session started with that the draft no longer holds. An id the start never had,
    /// such as a view the file names with no group, is not among them, so a dangling view is never dropped.
    private var removedGroupIDs: Set<GroupID> {
        Set(original.groups.map(\.id)).subtracting(resultingConfig.groups.map(\.id))
    }

    /// Lays out `items` as group `id` draws them, the shown group by default. The group switch and the pin are
    /// counted toward the width. A copy of an app is drawn as its row (`AppCopy.drawn`), so the layout
    /// is the one the bar draws, and every fit check agrees with it.
    func layout(_ items: [BarItem], group id: GroupID? = nil) -> LayoutResult {
        LayoutEngine.layout(
            drawnItems(items, of: id ?? layer), width: barWidth, gap: BarMargins.gap,
            edgeInset: BarMargins.edgeInset, switchWidth: switchWidth, pinWidth: drawnPinWidth)
    }

    /// The items the bar draws of `items` as group `id` holds them: the row `AppCopy.drawn` gives at the bar's
    /// width, and `items` unchanged for a group that is no copy or that the config does not hold. The row keeps the
    /// count, the order and the ids of `items`, so an index of the drawn row is an index of the stored items, and
    /// the stored items never change.
    private func drawnItems(_ items: [BarItem], of id: GroupID) -> [BarItem] {
        guard let stored = resultingConfig.groups.first(where: { $0.id == id }) else { return items }
        let laidOut = BarGroup(
            id: stored.id, name: stored.name, symbol: stored.symbol, items: items, app: stored.app)
        return AppCopy.drawn(of: laidOut, width: barWidth).items
    }

    /// The width of the group switch, or nil when the bar draws none. The switch is never dropped.
    private var switchWidth: CGFloat? {
        drawsGroupSwitch ? ItemDefaults.groupSwitchWidth : nil
    }

    /// The pin width to lay out with, and so the one every fit check of the session counts. The pin sits beside the
    /// group switch, so the bar draws it exactly where it draws the switch: with two or more groups, or with one group
    /// when the session reserves the app switch. Otherwise no pin is counted.
    private var drawnPinWidth: CGFloat? {
        switchWidth == nil ? nil : pinWidth
    }

    /// True when `items` hides no item that is drawn now, and the item with `id` is drawn after the edit. Comparing
    /// ids, not counts, catches a move that hides a different item than the one it draws.
    func fits(_ items: [BarItem], placing id: String, before current: [BarItem]) -> Bool {
        let drawnBefore = drawnIDs(current)
        let drawnAfter = drawnIDs(items)
        return drawnBefore.isSubset(of: drawnAfter) && drawnAfter.contains(id)
    }

    /// The ids of the items that the layout draws for `items` as group `id` holds them, the shown group by default.
    /// Neither the group switch nor the pin is an item, so neither has an id here.
    func drawnIDs(_ items: [BarItem], group id: GroupID? = nil) -> Set<String> {
        Set(
            layout(items, group: id).placements.compactMap { placement in
                placement.index < items.count ? items[placement.index].id : nil
            })
    }

    /// The item as it is placed: the same item, or a copy with a new id when its id is already on the group. The copy
    /// keeps the explicit width, so an Auto item stays Auto.
    static func uniqueID(for item: BarItem, avoiding current: [BarItem]) -> BarItem {
        let taken = Set(current.map(\.id))
        guard taken.contains(item.id) else { return item }
        var number = 2
        while taken.contains("\(item.id)-\(number)") {
            number += 1
        }
        return item.copy(id: "\(item.id)-\(number)", explicitWidth: item.explicitWidth)
    }
}
