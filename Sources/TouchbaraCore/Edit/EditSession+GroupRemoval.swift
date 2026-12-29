/// The group edits of taking a group away and of putting a prebuilt group back: what a removal takes out of
/// the list, which of its items it keeps in `unused`, what it does to the shown group and to the views that
/// name it, what the clear control does to the shown group, and the refusals a removal and a restore answer
/// with. Every edit here is one edit of one group, and a refused edit reaches nothing of the draft, so the
/// caller may show the reason and leave the groups exactly as the user found them.
extension EditSession {
    /// True when the draft holds more than the first group, `GroupLimits.countRange.lowerBound`, so a group may
    /// be taken away. A config holds one to sixteen groups (`GroupLimits.countRange`), so a config of one group
    /// offers no removal, and its one group stays. The count is the groups a save writes (`documentToSave`), so an
    /// unchanged app tab's copy does not count.
    public var canRemoveGroup: Bool {
        documentToSave.groups.count > GroupLimits.countRange.lowerBound
    }

    /// True when a save would hold fewer groups than `GroupLimits.countRange` allows, so one more group fits. A full
    /// list takes no group: `addGroup`, a restore and the add control all answer by this one rule. An unchanged app
    /// tab's copy is not saved, so it takes no room.
    public var canAddGroup: Bool {
        documentToSave.groups.count < GroupLimits.countRange.upperBound
    }

    /// The prebuilt groups the draft holds none of, in the menu order of `PrebuiltGroups.all`, so a restore
    /// offers the groups the app ships with and no group the draft already has.
    public var restorablePrebuiltGroups: [BarGroup] {
        let present = Set(resultingConfig.groups.map(\.id))
        return PrebuiltGroups.all.filter { !present.contains($0.id) }
    }

    /// True when the group with `id` holds at least one item, so taking the group away would take definitions
    /// away and the user has to confirm it first. An empty group needs no confirmation, and neither does an id
    /// no group of the config has, since neither holds anything that could be lost.
    public func removalNeedsConfirmation(_ id: GroupID) -> Bool {
        !(resultingConfig.items(for: id) ?? []).isEmpty
    }

    /// Takes the group with `id` out of the list. The group leaves `resultingConfig.groups` and keeps the
    /// order of the groups around it, its items go to `unused` where the keep rule keeps them, the views that
    /// name it are dropped (`ConfigDocument.dropViewReferences(to:)`), and the shown group becomes the group
    /// that now sits at the place the removed group held, or the last group when it was the last. An id the
    /// config has no group with is refused as `unknownGroup`, looked up first, a locked app tab's copy is refused
    /// as `appTabLocked`, and the last group of the config is refused as `lastGroup`, so a config keeps
    /// `GroupLimits.countRange`. A refused removal leaves the session as it was. An unchanged app tab's copy moves
    /// none of its items to `unused`, since it holds only the app's built-in view.
    @discardableResult
    public mutating func removeGroup(_ id: GroupID) -> GroupOutcome {
        guard let index = resultingConfig.groups.firstIndex(where: { $0.id == id }) else {
            return .refused(.unknownGroup)
        }
        guard !refusesEdits(to: id) else { return .refused(.appTabLocked) }
        guard canRemoveGroup else { return .refused(.lastGroup) }
        applyRemoval(of: id, at: index, keepsItems: !isUnchangedAppTabCopy(id))
        if id == appTabID {
            appTab = nil
        }
        return .applied
    }

    /// Puts the prebuilt group with `id` back at the end of the list, before the app tab's copy when the session holds
    /// one, so the copy stays last. The group is whole: its own id, name, icon and items as they ship, and
    /// the session shows it at once. Copies of its items leave `unused`, since they are on
    /// the group again. The refusals are answered in one order, so one config always gives one reason: an id
    /// no prebuilt group has is `notPrebuilt`, a group the draft already holds is `alreadyPresent`, a full
    /// list is `tooManyGroups` (`GroupLimits.countRange`), and a name another group already uses in another
    /// spelling of its case is `nameTaken` (`GroupNaming.problem`). A refused restore leaves the session as it
    /// was.
    @discardableResult
    public mutating func restoreGroup(_ id: GroupID) -> GroupOutcome {
        guard let restored = PrebuiltGroups.group(id) else { return .refused(.notPrebuilt) }
        if let refusal = restoreRefusal(of: restored) {
            return .refused(refusal)
        }
        insertBeforeAppTab(restored)
        layer = restored.id
        resultingConfig.unused.removeAll { unused in
            restored.items.contains { EditRules.isSameItem($0, unused) }
        }
        return .applied
    }

    /// What the clear control does to the group the popup shows. A copy of an app goes back to the view of that app
    /// at the width of the bar (`resetCopy`). A prebuilt group is a group the app ships with, so clearing it is the
    /// reset the config owner already knows (`reset`), and nothing else happens. A user group is emptied instead:
    /// every item of it goes through the keep rule of a removal, so a custom item can come back later, and the group
    /// is left with no item. Clearing a group that holds nothing changes no field of the draft.
    @discardableResult
    public mutating func resetOrClear() -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        guard clearResetsShownGroup else {
            moveKeptItems(items, of: layer)
            resultingConfig.setItems([], for: layer)
            return .applied
        }
        if let preset = shownCopyPreset {
            resetCopy(to: preset)
            return .applied
        }
        return reset(layer)
    }

    /// The reset of a copy of `preset`: its items become the items the app's view shows at the width of the
    /// bar (`AppCopy.fittedItems`). Of the items it held that are not among those, the keep rule decides
    /// which go to `unused`, as `reset(_:)` does for a prebuilt group, except an unchanged preset button of
    /// the app. That one never goes there, so one past the first page is offered as a tile
    /// (`AppCopy.leftovers`). Any other item, a changed preset button of the app or a button of another app,
    /// goes to `unused` when the keep rule keeps it. Every copy of a fitted item leaves `unused`, since the
    /// item is on the group again.
    private mutating func resetCopy(to preset: AppPreset) {
        let fitted = AppCopy.fittedItems(of: preset, width: barWidth)
        resetItems(of: layer, to: fitted) { !preset.items.contains($0) }
    }

    /// The three steps of a removal that was not refused: the group leaves the list, its items go through the keep
    /// step unless `keepsItems` is false, and the views that name it are dropped. The shown group is moved last, and
    /// only when the removal took the shown group away. The caller decides `keepsItems` before the call, since the
    /// group is no longer in the draft once it has left.
    private mutating func applyRemoval(of id: GroupID, at index: Int, keepsItems: Bool) {
        let removed = resultingConfig.groups.remove(at: index)
        if keepsItems {
            moveKeptItems(removed.items, of: id)
        }
        resultingConfig.dropViewReferences(to: [id])
        moveShownGroupOff(index, wasShown: layer == id)
    }

    /// The keep step that a removal, a clear and a reset share: every item of `items` the keep rule keeps goes
    /// to `unused`, in the order of `items` (`EditRules.isKept`, `EditRules.keep`), so a custom item of the group
    /// comes back later and a switch button stays an item it can be put back on. A spacer, a built-in and an
    /// item another group still holds stay out, since none of the three is a definition the user could lose,
    /// and an item on two groups would be drawn twice. `EditRules.isKept` reads the items of every group except
    /// `id`, so the items the group gives up are never counted as the copy of themselves.
    mutating func moveKeptItems(_ items: [BarItem], of id: GroupID) {
        for item in items where EditRules.isKept(item, from: id, in: resultingConfig) {
            EditRules.keep(item, in: &resultingConfig)
        }
    }

    /// Moves the shown group off the place the removed group held: the group that now sits at `index` of the
    /// shortened list, or the last group of it when the removed group was the last. A removal of another group
    /// leaves what the popup shows alone, so only the removal of the shown group moves it.
    private mutating func moveShownGroupOff(_ index: Int, wasShown: Bool) {
        guard wasShown else { return }
        let remaining = resultingConfig.groups
        // The list is never empty here, since the last group of a config may not be removed, but the shown group
        // has to stay a group of the config, so an empty list leaves it alone rather than crashing.
        guard !remaining.isEmpty else { return }
        layer = remaining[min(index, remaining.count - 1)].id
    }

    /// The refusal the prebuilt group `group` has as one to restore, or nil when it may go back: the draft
    /// already holds a group with its id, the list is full, or another group already uses its name. The three
    /// are answered in this order, so one config always gives one reason.
    private func restoreRefusal(of group: BarGroup) -> GroupRefusal? {
        guard resultingConfig.items(for: group.id) == nil else { return .alreadyPresent }
        guard canAddGroup else { return .tooManyGroups }
        guard !nameIsTaken(group.name) else { return .nameTaken }
        return nil
    }

    /// True when another group of the draft already uses `name` in another spelling of its case, which the
    /// restored group could not take. `GroupNaming.problem` is the one place that reads a name against the
    /// groups, the same reading `ConfigDocument` uses to refuse two groups with one name.
    private func nameIsTaken(_ name: String) -> Bool {
        let problem = GroupNaming.problem(with: name, in: resultingConfig.groups, renaming: nil)
        return problem == GroupNameProblem.duplicate
    }
}
