import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The group commands of the Settings > Functions tab: the groups column's add, remove, move, rename, icon and restore
/// commands, and the Reset Group button. Each command asks the draft for its edit. The rules the list decides
/// (where a move lands, whether a name changes the group) come from `GroupListCommandRule` in Core, whether a removal
/// asks first comes from `EditSession.removalNeedsConfirmation`, and what the controls offer comes from
/// `GroupControls`. A command that changes nothing does nothing and shows nothing. The draft redraws the tab through
/// the session, so these handlers do not redraw it, except a rename, which the list must show again from inside its
/// own commit. Main thread only.
extension FunctionsSettingsViewController {
    /// Hands every command of the groups column to its handler here, so the column changes no group itself.
    func bindGroupList() {
        let groupList = controls.groupList
        groupList.onAdd = { [weak self] in
            self?.addGroup()
        }
        groupList.onCommand = { [weak self] command, id in
            self?.runGroupCommand(command, for: id)
        }
        groupList.onRestore = { [weak self] id in
            self?.restoreGroup(id)
        }
        groupList.onMove = { [weak self] id, index in
            self?.moveGroup(id, to: index)
        }
        groupList.onRename = { [weak self] id, name in
            self?.renameGroup(id, to: name)
        }
        groupList.onChooseSymbol = { [weak self] id, symbol in
            self?.chooseSymbol(symbol, for: id)
        }
    }

    /// The + control: a group is added and shown, and its name opens for typing at once. A full list refuses
    /// the add with its own note, and then no name opens.
    func addGroup() {
        guard let id = session.draft.addGroup() else { return }
        controls.groupList.beginRename(of: id)
    }

    /// A command the list asks of the group `id`: Remove, or Move Up or Move Down. Rename never comes here, since the
    /// list opens the name itself.
    func runGroupCommand(_ command: GroupListCommand, for id: GroupID) {
        switch command {
        case .remove:
            removeGroup(id)
        case .moveUp, .moveDown:
            moveGroup(id, by: command)
        case .rename:
            break
        }
    }

    /// Moves the group `id` one place, as Move Up or Move Down asks. The target comes from
    /// `GroupListCommandRule`, and a move that would leave the list does nothing and shows nothing.
    func moveGroup(_ id: GroupID, by command: GroupListCommand) {
        guard let groups = session.draft.session?.resultingConfig.groups,
            let index = groups.firstIndex(where: { $0.id == id }),
            let target = GroupListCommandRule.moveTarget(command, from: index, count: groups.count)
        else { return }
        session.draft.moveGroup(id, to: target)
    }

    /// Moves the group `id` to the place `index` among the groups, where a drop put it. The list refuses a drop that
    /// changes nothing, so every move that reaches the draft changes the order.
    func moveGroup(_ id: GroupID, to index: Int) {
        session.draft.moveGroup(id, to: index)
    }

    /// The remove control and the Delete key: a group with items asks first, and an empty group goes at once.
    func removeGroup(_ id: GroupID) {
        let config = session.draft.session?.resultingConfig
        guard let name = config?.groups.first(where: { $0.id == id })?.name else { return }
        guard session.draft.session?.removalNeedsConfirmation(id) == true else {
            session.draft.removeGroup(id)
            return
        }
        askRemoval(of: id, named: name)
    }

    /// The question a removal asks, as a sheet on the window of the tab. Cancel is the default button and Remove
    /// the destructive one. Only Remove takes the group away, so Cancel, Esc or a sheet that ends without an answer
    /// keeps it. With no window the question cannot be asked, so nothing is removed.
    private func askRemoval(of id: GroupID, named name: String) {
        guard let window = view.window else { return }
        let alert = NSAlert()
        alert.messageText = GroupControls.removalQuestion(name: name)
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Remove").hasDestructiveAction = true
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertSecondButtonReturn, let self else { return }
            self.session.draft.removeGroup(id)
        }
    }

    /// The Restore entry of the action menu: the prebuilt group `id` comes back at the end of the list. A refused
    /// restore shows its note in the status line.
    func restoreGroup(_ id: GroupID) {
        session.draft.restoreGroup(id)
    }

    /// The name the list committed for the group `id`. An unchanged name is no change and reaches the draft as nothing,
    /// and any other name is stored. The list is drawn again from here, from inside its own commit, so the field that
    /// closes shows the group's name as the draft holds it now.
    func renameGroup(_ id: GroupID, to name: String) {
        let current = session.draft.session?.resultingConfig.groups.first(where: { $0.id == id })?.name
        if let current, GroupListCommandRule.renameChanges(current: current, to: name) {
            session.draft.renameGroup(id, to: name)
        }
        refresh()
    }

    /// The icon the popover chose for the group `id`: the draft stores it, and the list follows the draft.
    func chooseSymbol(_ symbol: String, for id: GroupID) {
        session.draft.setSymbol(symbol, of: id)
    }

    /// What the group controls offer for the draft as it is now, read with the same read-only answer the list is given.
    /// Nil while no draft is loaded, which leaves the footer with nothing to show.
    func currentGroupControls() -> GroupControls? {
        guard let draft = session.draft.session else { return nil }
        return GroupControls(session: draft, isReadOnly: session.isReadOnly)
    }

    /// Reset Group, or Clear Group for a user group, and whether it may run, both as the group controls say. With no
    /// draft loaded the button is off and keeps its title.
    func refreshGroupButtons(_ groupControls: GroupControls?) {
        controls.resetButton.isEnabled = groupControls?.canReset ?? false
        if let groupControls {
            controls.resetButton.title = groupControls.resetTitle
        }
    }
}
