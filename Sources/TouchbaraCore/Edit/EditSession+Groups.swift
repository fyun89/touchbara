/// Why a group operation was refused. A refused operation reaches nothing of the draft, so the caller may
/// show the reason and leave the group exactly as the user found it.
public enum GroupRefusal: Equatable, Sendable, CaseIterable {
    /// The draft already holds as many groups as `GroupLimits.countRange` allows, so `addGroup` adds none.
    case tooManyGroups
    /// The group is the last one of the config. A config keeps 1 to 16 groups, so the
    /// last group may never be taken away.
    case lastGroup
    /// The config has no group with that id, so there is nothing to rename, to give an icon, or to move.
    case unknownGroup
    /// The name holds no text at all, once the control characters are dropped and the edges are trimmed
    /// (`GroupNaming.cleaned`). A group always shows a name.
    case nameEmpty
    /// The name is longer than `GroupLimits.nameLengthRange` allows, counted after the text is cleaned.
    case nameTooLong
    /// Another group already uses the name in another spelling of its case (`GroupNaming.problem`).
    case nameTaken
    /// The index is not a place a group may end at, which are 0 to the last place of the whole list.
    case invalidIndex
    /// No prebuilt group has that id, so there is nothing to restore a group from.
    case notPrebuilt
    /// The group is already in the config, so there is nothing to put there.
    case alreadyPresent
    /// The group is the app tab's copy while the tab is locked, since a full list has no room for its changes. The
    /// lock refuses its rename, its icon, its place and its removal.
    case appTabLocked
}

/// The result of a group operation that changes one group of the draft in place.
public enum GroupOutcome: Equatable, Sendable {
    /// The operation applied, so the draft holds the change.
    case applied
    /// Nothing reached the draft, and the refusal says why.
    case refused(GroupRefusal)
}

/// The result of `addGroup()`. `.added` carries the id of the new group, so the caller can show it or edit
/// it next.
public enum GroupAddOutcome: Equatable, Sendable {
    /// An empty group joined the end of the list under this id, and the session shows it.
    case added(GroupID)
    /// No group was added, and the refusal says why.
    case refused(GroupRefusal)
}

/// The group edits of an edit session: adding an empty group, renaming it, giving it an icon and moving it
/// in the menu order. Each one is one field of one group, and a refused edit leaves the draft as it was.
extension EditSession {
    /// Every group id the config already refers to, which a new group has to leave free: the ids of the
    /// groups, the target of every `switchGroup` button on a group or waiting in `unused`, the main view, the
    /// group that holding fn shows, and every app pin that is an id, of the draft and of the document the
    /// session started with alike, so an id the draft stops naming stays taken, since the config owner holds
    /// references to it and carries them onto the draft at save. `GroupID.appView` is always among them,
    /// whatever the config holds, since the app view is a group of its own, and so is the id of every
    /// prebuilt group.
    public var reservedGroupIDs: Set<GroupID> {
        var reserved = Self.idsNamed(by: resultingConfig)
        reserved.formUnion(Self.idsNamed(by: original))
        reserved.formUnion(PrebuiltGroups.all.map(\.id))
        reserved.insert(GroupID.appView)
        return reserved
    }

    /// Adds an empty group named with the first name no group uses and given the first id that name is free of,
    /// and shows it, so the user can fill it right away. The group joins the end of the list, before the
    /// app tab's copy when the session holds one, so the copy stays the last group. A full list is
    /// refused as `tooManyGroups` and nothing reaches the draft. No fit is checked here: an add may make the bar
    /// drop items, which the user sees and can fix by moving the group.
    @discardableResult
    public mutating func addGroup() -> GroupAddOutcome {
        guard canAddGroup else {
            return .refused(.tooManyGroups)
        }
        let name = GroupNaming.freshName(in: resultingConfig.groups)
        let id = GroupNaming.id(for: name, reserved: reservedGroupIDs)
        let added = BarGroup(id: id, name: name, symbol: BarGroup.defaultSymbol, items: [])
        insertBeforeAppTab(added)
        layer = id
        return .added(id)
    }

    /// Stores the name `raw` on the group with `id`, as `GroupNaming.cleaned` keeps it, and keeps its id,
    /// its icon and its items. The group is looked up first, so an unknown id is `unknownGroup` whatever
    /// the text holds, and a locked app tab's copy is then refused as `appTabLocked`. The name is checked
    /// with `GroupNaming.problem`, the group being renamed keeping its own name. The id never changes, so a
    /// group a name leaves behind keeps it.
    @discardableResult
    public mutating func renameGroup(_ id: GroupID, to raw: String) -> GroupOutcome {
        guard let index = groupIndex(of: id) else { return .refused(.unknownGroup) }
        guard !refusesEdits(to: id) else { return .refused(.appTabLocked) }
        guard let refusal = nameRefusal(raw, renaming: id) else {
            replaceGroup(at: index, name: GroupNaming.cleaned(raw), symbol: nil)
            return .applied
        }
        return .refused(refusal)
    }

    /// Stores `symbol` exactly as given as the icon of the group with `id`, and keeps its id, its name and
    /// its items. An icon is one field of one group, so nothing else of the draft changes. A locked app tab's
    /// copy is refused as `appTabLocked`.
    @discardableResult
    public mutating func setSymbol(_ symbol: String, of id: GroupID) -> GroupOutcome {
        guard let index = groupIndex(of: id) else { return .refused(.unknownGroup) }
        guard !refusesEdits(to: id) else { return .refused(.appTabLocked) }
        replaceGroup(at: index, name: nil, symbol: symbol)
        return .applied
    }

    /// Moves the group with `id` so that it ends up at `index` among all groups, where 0 and the last place
    /// of the whole list are both places it may take. The shown group is left alone, so a move never changes
    /// what the popup shows, and no item changes group. A move to the place the group already holds changes
    /// no field of the draft. The app tab's copy stays the last group: a group moved past it lands just before
    /// it, and a move of the copy leaves it last (`placeForMovedGroup`). A locked copy is refused
    /// as `appTabLocked`.
    @discardableResult
    public mutating func moveGroup(_ id: GroupID, to index: Int) -> GroupOutcome {
        guard let from = groupIndex(of: id) else { return .refused(.unknownGroup) }
        guard !refusesEdits(to: id) else { return .refused(.appTabLocked) }
        var remaining = resultingConfig.groups
        let moved = remaining.remove(at: from)
        guard index >= 0, index <= remaining.count else { return .refused(.invalidIndex) }
        remaining.insert(moved, at: placeForMovedGroup(moved, to: index, among: remaining))
        resultingConfig.groups = remaining
        return .applied
    }

    /// The place the group with `id` holds in the list of the draft, or nil when the config has no group with
    /// that id. Every operation on one group looks the group up here first, so an unknown id has one answer.
    private func groupIndex(of id: GroupID) -> Int? {
        resultingConfig.groups.firstIndex { $0.id == id }
    }

    /// Rebuilds the group at `index` with `name` or `symbol` where they are given, and keeps the other field,
    /// the id, the items and the app as they are. `BarGroup` holds `let` fields, so a changed field is a new group
    /// stored at the same place in the list.
    private mutating func replaceGroup(at index: Int, name: String?, symbol: String?) {
        let current = resultingConfig.groups[index]
        let keptName = name ?? current.name
        let keptSymbol = symbol ?? current.symbol
        let rebuilt = BarGroup(
            id: current.id, name: keptName, symbol: keptSymbol, items: current.items, app: current.app)
        resultingConfig.groups[index] = rebuilt
    }

    /// The refusal the text `raw` has as the new name of the group with `renaming`, or nil when a group can
    /// take it. `GroupNaming.problem` gives the problem, and each of its three problems is the refusal the
    /// caller sees.
    private func nameRefusal(_ raw: String, renaming id: GroupID) -> GroupRefusal? {
        let groups = resultingConfig.groups
        guard let problem = GroupNaming.problem(with: raw, in: groups, renaming: id) else { return nil }
        switch problem {
        case .empty:
            return .nameEmpty
        case .tooLong:
            return .nameTooLong
        case .duplicate:
            return .nameTaken
        }
    }

    /// The ids one document names as groups: the id of each of its groups, the target of every
    /// `switchGroup` button on a group of it and waiting in its `unused`, every app pin value that is an id,
    /// its main view, its Secondary Group and the group its fn hold chooses, each when set. This one rule
    /// serves both the draft and the document the session started with, so the two are read the same way.
    static func idsNamed(by document: ConfigDocument) -> Set<GroupID> {
        var named = Set(document.groups.map(\.id))
        named.formUnion(switchTargets(in: document))
        named.formUnion(pinnedViews(in: document))
        if let mainView = document.mainView {
            named.insert(mainView)
        }
        if let secondaryGroup = document.secondaryGroup {
            named.insert(secondaryGroup)
        }
        if case .group(let chosen) = document.fnHold {
            named.insert(chosen)
        }
        return named
    }

    /// The ids the `switchGroup` buttons `document` names, whether they sit on the items of a group or
    /// wait in `unused`. A switch button is an ordinary item, and it names its target whether or not the
    /// document has a group with that id, so the id stays taken.
    private static func switchTargets(in document: ConfigDocument) -> Set<GroupID> {
        let onGroups = document.groups.flatMap(\.items)
        return Set((onGroups + document.unused).compactMap { Self.switchTarget(of: $0) })
    }

    /// The ids of every app pin `document` holds that is a group id. A pin that holds no id names no group,
    /// so it reserves nothing (`GroupID`).
    private static func pinnedViews(in document: ConfigDocument) -> Set<GroupID> {
        Set(document.appMainViews.values.compactMap { GroupID($0) })
    }

    /// The id `item` names as a `switchGroup` button, or nil when `item` is no switch button.
    private static func switchTarget(of item: BarItem) -> GroupID? {
        guard case .button(.switchGroup(let target)) = item.kind else { return nil }
        return target
    }
}
