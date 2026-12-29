import CoreGraphics

/// The provisional copy of an app's built-in view that an app tab holds, as the session made it. A copy
/// that differs from `created` has changed.
struct AppTab: Equatable, Sendable {
    /// The built-in view the copy is of, which names the app and gives the items.
    let preset: AppPreset
    /// The copy as the session made it: the items the view shows at the bar width, and the name and id the
    /// copy keeps while no outside group takes them.
    var created: BarGroup
}

/// The refusal of a button that works only while its app is in front, dropped onto a group the bar shows
/// with no app in front. The note names the use of the group and the app, and the
/// popup shows it.
public struct FrontOnlyDrop: Equatable, Sendable {
    /// A use that shows a group with no app in front. A group chosen for two uses is named by the first of
    /// them.
    public enum Use: Equatable, Sendable {
        /// The Default Group, shown with no app in front.
        case defaultGroup
        /// The Secondary Group, shown with no app in front.
        case secondaryGroup
        /// The group that holding fn shows, while fn is held with no app in front.
        case holdingFn

        /// The use as the note names it.
        var word: String {
            switch self {
            case .defaultGroup: "Default"
            case .secondaryGroup: "Secondary"
            case .holdingFn: "Holding fn"
            }
        }
    }

    /// The use of the group the drop was refused on.
    public let use: Use
    /// The name of the app the button works with, such as "Chrome".
    public let app: String

    /// The note the popup shows, such as "Not on the Default group: works only with Chrome in front".
    public var note: String {
        "Not on the \(use.word) group: works only with \(app) in front"
    }
}

extension EditSession {
    /// Opens the app tab of `appPreset` over `config`: the session on `config`, with a copy of the app's
    /// built-in view appended last and shown. The copy takes the first free name of its app and the id that
    /// name gives. Returns nil when `config` holds no group, since the session would have nothing to show.
    public init?(
        config: ConfigDocument, appPreset: AppPreset, barWidth: CGFloat, pinWidth: CGFloat? = nil,
        reservesAppSwitch: Bool = false, appCommandOffers: [BarItem] = []
    ) {
        guard let first = config.groups.first?.id else { return nil }
        self.init(
            config: config, layer: first, barWidth: barWidth, pinWidth: pinWidth,
            reservesAppSwitch: reservesAppSwitch, appCommandOffers: appCommandOffers)
        let name = AppCopy.name(for: appPreset, in: resultingConfig.groups)
        let id = GroupNaming.id(for: name, reserved: reservedGroupIDs)
        let created = BarGroup(
            id: id, name: name, symbol: AppCopy.symbol(for: appPreset),
            items: AppCopy.fittedItems(of: appPreset, width: barWidth), app: appPreset.bundleID)
        resultingConfig.groups.append(created)
        layer = id
        appTab = AppTab(preset: appPreset, created: created)
    }

    /// The id of the app tab's copy, or nil when the session holds no app tab.
    public var appTabID: GroupID? {
        appTab?.created.id
    }

    /// The copy as the draft holds it now, or nil when the session holds no app tab.
    var appTabGroup: BarGroup? {
        guard let id = appTabID else { return nil }
        return resultingConfig.groups.first { $0.id == id }
    }

    /// The groups of the draft other than the app tab's copy, in draft order.
    var otherGroups: [BarGroup] {
        resultingConfig.groups.filter { $0.id != appTabID }
    }

    /// True when the copy is unchanged on a full list. An edit of an unchanged copy would have no room in
    /// the saved file, so the session refuses it (`refusesEdits(to:)`). A changed copy is not locked, since
    /// its save is refused at Done instead.
    public var isAppTabLocked: Bool {
        appTab != nil && !isAppTabChanged && otherGroups.count >= GroupLimits.countRange.upperBound
    }

    /// True when the copy differs from the copy the session made: an edit, a width, a rename or an icon
    /// change.
    public var isAppTabChanged: Bool {
        guard let tab = appTab, let copy = appTabGroup else { return false }
        return copy != tab.created
    }

    /// True when `id` is the app tab's copy and the copy is unchanged, so it holds only the app's built-in view.
    /// Taking such a copy away moves none of its items to `unused`. It reads the draft, so call it
    /// before the copy leaves the draft.
    func isUnchangedAppTabCopy(_ id: GroupID) -> Bool {
        id == appTabID && !isAppTabChanged
    }

    /// True when an edit of `group` is refused because the group is the locked app tab's copy: its name, icon,
    /// place, removal, items and width alike.
    func refusesEdits(to group: GroupID) -> Bool {
        isAppTabLocked && group == appTabID
    }

    /// The document a save writes. The copy is in it once it has changed or once a view, an app pin or a switch
    /// button names it, so an unchanged copy that nothing names never reaches the file, and a named copy is never
    /// dropped.
    public var documentToSave: ConfigDocument {
        isAppTabChanged || isAppTabNamed ? resultingConfig : withoutAppTab
    }

    /// The document of a save the user did not ask for, such as one on a signal that ends the session. It holds the
    /// other tabs' changes, and the copy only while something names it and the list has room for it.
    /// That save cannot be refused, so a named copy that would take the file past the group limit is left out, as
    /// `withoutAppTab` leaves it: the views that name it are dropped, and a switch button that names it stays and names
    /// nothing. Such a save makes no copy that nothing uses and pins nothing.
    public var documentForSignalSave: ConfigDocument {
        let keepsCopy = isAppTabNamed && resultingConfig.groups.count <= GroupLimits.countRange.upperBound
        return keepsCopy ? resultingConfig : withoutAppTab
    }

    /// True when a view, an app pin or a switch button of the draft names the copy. The copy's own items do not
    /// count, since they leave with the copy. A named copy is saved even while it is unchanged.
    var isAppTabNamed: Bool {
        guard let copyID = appTabID else { return false }
        var others = resultingConfig
        others.groups.removeAll { $0.id == copyID }
        return Self.idsNamed(by: others).contains(copyID)
    }

    /// Puts `group` into the draft just before the app tab's copy, so the copy stays the last group.
    /// With no app tab the group goes last.
    mutating func insertBeforeAppTab(_ group: BarGroup) {
        let place = resultingConfig.groups.firstIndex { $0.id == appTabID } ?? resultingConfig.groups.count
        resultingConfig.groups.insert(group, at: place)
    }

    /// The place a group moved to `index` takes among `remaining`, the groups without it. The copy of the app tab
    /// stays the last group: a moved copy takes the last place, and any other group lands no later than the copy's
    /// place, just before the copy. With no app tab, `index` is the place.
    func placeForMovedGroup(_ moved: BarGroup, to index: Int, among remaining: [BarGroup]) -> Int {
        if moved.id == appTabID {
            return remaining.count
        }
        guard let copyPlace = remaining.firstIndex(where: { $0.id == appTabID }) else { return index }
        return min(index, copyPlace)
    }

    /// The draft without the copy, with the views that name the copy dropped, as the views of a removed
    /// group are.
    var withoutAppTab: ConfigDocument {
        guard let copyID = appTabID else { return resultingConfig }
        var document = resultingConfig
        document.groups.removeAll { $0.id == copyID }
        document.dropViewReferences(to: [copyID])
        return document
    }

    /// The refusal of a save that would write more groups than `GroupLimits.countRange` allows, or nil. A
    /// refused save leaves the session open.
    public var saveRefusal: GroupRefusal? {
        documentToSave.groups.count > GroupLimits.countRange.upperBound ? .tooManyGroups : nil
    }

    /// The pin a save carries to the config owner: the copy's app, pointing at the copy. Nil while the copy
    /// is unchanged.
    public var appPin: ConfigOwner.AppPin? {
        guard let tab = appTab, isAppTabChanged, let copy = appTabGroup else { return nil }
        return ConfigOwner.AppPin(bundleID: tab.preset.bundleID, view: copy.id)
    }

    /// The refusal of a button that works only with its app in front, dropped onto a group the bar shows
    /// with no app in front. Nil when the button has no press target, since it works from anywhere, or when
    /// no use chooses the group.
    public func frontOnlyDrop(of item: BarItem, onto group: GroupID) -> FrontOnlyDrop? {
        guard let bundleID = AppCopy.pressTarget(for: item), let use = chosenUse(of: group) else {
            return nil
        }
        return FrontOnlyDrop(use: use, app: AppPresets.preset(for: bundleID)?.name ?? bundleID)
    }

    /// The use the config chooses `group` for, checked in the order Default, Secondary and holding fn, or
    /// nil.
    private func chosenUse(of group: GroupID) -> FrontOnlyDrop.Use? {
        if resultingConfig.mainView == group { return .defaultGroup }
        if resultingConfig.secondaryGroup == group { return .secondaryGroup }
        if case .group(let held) = resultingConfig.fnHold, held == group { return .holdingFn }
        return nil
    }

    /// Puts the copy back at the end of the draft after an outside write took the other groups over, with
    /// its edits kept. The copy keeps its name and id while no outside group takes them. When one does, the
    /// copy takes the next free name of its app and the id that name gives, and the baseline takes that
    /// name, so the change is not a change of the copy. The shown group follows the copy when its id
    /// changes. The draft must hold no copy yet, which `rebase` ensures by building it from the other
    /// groups and the written ones.
    mutating func reappendAppTab(edited copy: BarGroup?) {
        guard let tab = appTab, let edited = copy else { return }
        let others = resultingConfig.groups
        let keepsName = GroupNaming.freshName(in: others, base: edited.name) == edited.name
        let name = keepsName ? edited.name : AppCopy.name(for: tab.preset, in: others)
        let keepsID = keepsName && !isHeldElsewhere(edited.id)
        let id = keepsID ? edited.id : GroupNaming.id(for: name, reserved: reservedGroupIDs)
        let wasShown = layer == edited.id
        resultingConfig.groups.append(
            BarGroup(id: id, name: name, symbol: edited.symbol, items: edited.items, app: edited.app))
        if wasShown {
            layer = id
        }
        let baselineName = keepsName ? tab.created.name : name
        let created = BarGroup(
            id: id, name: baselineName, symbol: tab.created.symbol, items: tab.created.items,
            app: tab.created.app)
        appTab = AppTab(preset: tab.preset, created: created)
    }

    /// True when another group of the draft holds `id`, when the document the session started with names it, or
    /// when it is a prebuilt group's id or the app view's. The draft's own references to the copy's id do not count:
    /// they are the copy's references, so they stay valid while the copy keeps its id.
    private func isHeldElsewhere(_ id: GroupID) -> Bool {
        let fixed = Self.idsNamed(by: original).union(PrebuiltGroups.all.map(\.id)).union([GroupID.appView])
        return resultingConfig.groups.contains { $0.id == id } || fixed.contains(id)
    }
}
