import AppKit
import TouchbaraCore

/// What the views of the Functions tab ask of the tab: the seven buttons, the key commands the two lists
/// read, the drops the two lists accept, and the entries of the right-click menu of one row. Every handler
/// here asks the pure rules of Core the question that belongs to it and hands the answer to the session's
/// draft, so no rule lives in the tab, and the tab redraws through the session's `onChange` and not through
/// these handlers. Main thread only.
extension FunctionsSettingsViewController {
    /// Takes the item the Displayed list holds selected out of the bar, which is what the Hide button and the
    /// Command with Delete keys ask for. The draft refuses the edit with its own note when the bar will not
    /// allow it, and that note reaches the status line.
    @objc func hidePressed() {
        guard !session.isReadOnly, let id = selectedDisplayedID() else { return }
        session.draft.hide(id)
    }

    /// Moves the selected Displayed row one place up: the up button and Command and Option with the up arrow.
    /// The draft refuses a row with nothing above it and says so in the status line.
    @objc func moveUpPressed() {
        moveSelectedRow(by: -1)
    }

    /// Moves the selected Displayed row one place down: the down button and Command and Option with the down
    /// arrow. The draft refuses a row with no item after it and says so in the status line.
    @objc func moveDownPressed() {
        moveSelectedRow(by: 1)
    }

    /// Moves the item of the selected Displayed row `offset` places. Nothing happens when no row is selected
    /// or when it is the pinned group switch row, which stands for no item of the bar.
    private func moveSelectedRow(by offset: Int) {
        guard !session.isReadOnly, let id = selectedDisplayedID() else { return }
        session.draft.move(id, by: offset)
    }

    /// Puts the prebuilt items of the shown group back, which is what the Reset Group button promises: the
    /// edits of this group go, and the draft of the others stays.
    @objc func resetPressed() {
        guard !session.isReadOnly else { return }
        session.draft.resetGroup()
    }

    /// Places the entry the Hidden list holds selected on the shown group, after the item the Displayed list
    /// holds selected, or at the end of the items when no movable row is selected there. Nothing happens
    /// while no Hidden row is selected, since then there is no entry to place.
    @objc func showPressed() {
        guard !session.isReadOnly, let entry = selectedHiddenEntry, let list = currentHiddenList()
        else { return }
        showHiddenEntry(entry, in: list)
    }

    /// Places the entry a double clicked Hidden row holds: the row is selected first, so the Show handler
    /// acts on it and not on the selection of the moment.
    func showHiddenRow(at row: Int) {
        guard !session.isReadOnly else { return }
        controls.hidden.selectedIndex = row
        showPressed()
    }

    /// Puts the draft back to what config.json holds, which is what the Revert button promises. The draft
    /// reports the change through the session, so the tab redraws itself and nothing follows here.
    @objc func revertPressed() {
        guard !session.isReadOnly else { return }
        session.revert()
    }

    /// Writes the draft to config.json. The session redraws the tab with the outcome of the save, so the colour of the
    /// message line follows it without a redraw from here.
    @objc func savePressed() {
        guard !session.isReadOnly else { return }
        session.save()
    }

    /// Opens the folder config.json lives in, which is the one button of the status line while the file
    /// cannot be used.
    @objc func openConfigFolderPressed() {
        openConfigFolder()
    }

    /// Ends Edit Bar, which is the same action as the menu's Save, so both places do one thing.
    @objc func doneEditingPressed() {
        session.doneEditingBar()
    }

    /// Runs the command a key press asked for in one of the lists: the handler of the button that stands for
    /// the same command, and nothing at all while that button is disabled, which is what the flags of the
    /// pure rule say. Which key asks for which command is answered by `FunctionsKeyRule` in the pane.
    func run(_ command: FunctionsKeyCommand) {
        let actions = currentActions(model: session.draft.listModel)
        guard let actions, allowed(command, in: actions) else { return }
        switch command {
        case .hide:
            hidePressed()
        case .moveUp:
            moveUpPressed()
        case .moveDown:
            moveDownPressed()
        case .show:
            showPressed()
        }
    }

    /// Whether `command` may run: the flag of the button it stands for, so that a key never does what its own
    /// button refuses while the row it needs is not selected.
    private func allowed(_ command: FunctionsKeyCommand, in actions: FunctionsActions) -> Bool {
        switch command {
        case .hide:
            return actions.canHide
        case .moveUp:
            return actions.canMoveUp
        case .moveDown:
            return actions.canMoveDown
        case .show:
            return actions.canShow
        }
    }

    /// Whether a drop of `payload` on `list` at `row` is allowed: `FunctionsDropRule` answers it from the
    /// model of the draft, and nothing is allowed while the tab is read-only or while no draft is loaded,
    /// since then there is no list to drop into.
    func allowsDrop(_ payload: FunctionsDragPayload, on list: FunctionsDropList, at row: Int) -> Bool {
        guard !session.isReadOnly, let model = session.draft.listModel else { return false }
        return FunctionsDropRule.command(for: payload, on: list, row: row, model: model) != nil
    }

    /// Performs the drop the pane reports and answers whether the draft applied it: the command is asked of
    /// the same rule that allowed the drop, and the draft does what that command says and nothing else.
    func performDrop(_ payload: FunctionsDragPayload, on list: FunctionsDropList, at row: Int) -> Bool {
        guard !session.isReadOnly, let model = session.draft.listModel,
            let command = FunctionsDropRule.command(for: payload, on: list, row: row, model: model)
        else { return false }
        switch command {
        case .move(let id, let to):
            return session.draft.move(id, to: to)
        case .show(let inventoryIndex, let at):
            return session.draft.show(inventoryIndex: inventoryIndex, at: at)
        case .showInstalled(let id, let at):
            return showInstalledRow(id: id, at: at)
        case .showAppCommand(let id, let place):
            return session.draft.showAppCommand(id: id, at: place) != nil
        case .hide(let id):
            return session.draft.hide(id)
        }
    }

    /// The entries of the right-click menu of `row` in `list`: Hide, Move Up and Move Down on a Displayed
    /// row, and Show on a Hidden one, each enabled by the same pure rule the buttons follow and read with
    /// that row selected, so the menu says what the row itself can take. A builder button adds Edit Button...
    /// and Delete Button... behind a separator. Nil while no draft is loaded, and for a heading or a message, which
    /// leave the row without a menu, since an unloaded tab shows no row to right-click and a heading is no item.
    func menuItems(in list: FunctionsDropList, at row: Int) -> [FunctionsContextItem]? {
        guard session.draft.listModel != nil, controls.pane(for: list).rowID(atRow: row) != nil else {
            return nil
        }
        switch list {
        case .displayed:
            return displayedMenuItems(at: row) + builderMenuItems(in: list, at: row)
        case .hidden:
            return hiddenMenuItems(at: row) + builderMenuItems(in: list, at: row)
        }
    }

    /// The three entries of a Displayed row, each enabled as the buttons of the tab would be with that row
    /// selected. The pane selects the row before it builds the menu, so picking an entry acts on that row and
    /// not on the selection of the moment.
    private func displayedMenuItems(at row: Int) -> [FunctionsContextItem] {
        let actions = currentActions(
            model: session.draft.listModel, displayedSelection: row, hiddenEntry: nil)
        return [
            rowEntry(
                title: "Hide", isEnabled: actions?.canHide ?? false,
                handler: { [weak self] in
                    self?.hidePressed()
                }),
            rowEntry(
                title: "Move Up", isEnabled: actions?.canMoveUp ?? false,
                handler: { [weak self] in
                    self?.moveUpPressed()
                }),
            rowEntry(
                title: "Move Down", isEnabled: actions?.canMoveDown ?? false,
                handler: { [weak self] in
                    self?.moveDownPressed()
                })
        ]
    }

    /// The one entry of a Hidden row, enabled as the Show button would be with that row selected.
    private func hiddenMenuItems(at row: Int) -> [FunctionsContextItem] {
        let actions = currentActions(
            model: session.draft.listModel, displayedSelection: nil, hiddenEntry: hiddenEntry(atRow: row))
        return [
            rowEntry(
                title: "Show", isEnabled: actions?.canShow ?? false,
                handler: { [weak self] in
                    self?.showPressed()
                })
        ]
    }

    /// One entry of a row menu: its words, whether the rule of that row enables it, and the handler that runs
    /// the button of the same name. The handler holds the tab weakly, since the pane keeps the entries of the
    /// last menu it built, and a tab must not be kept alive by a menu that is closed.
    private func rowEntry(
        title: String, isEnabled: Bool, handler: @escaping () -> Void
    ) -> FunctionsContextItem {
        FunctionsContextItem(title: title, isEnabled: isEnabled, handler: handler)
    }
}
