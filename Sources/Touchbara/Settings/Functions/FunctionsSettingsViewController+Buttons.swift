import AppKit
import TouchbaraCore
import TouchbaraSystem

/// Where an edit sheet was opened from: the list and the id of the row it held selected, so that a delete can
/// move the selection of that list to the row that followed.
struct ButtonSheetOrigin {
    /// The list the button was opened from.
    let list: FunctionsDropList
    /// The id of the row the button stood on when the sheet opened, which is the id of its item.
    let rowID: String
}

/// The builder's part of the Functions tab: New Button…, Edit…, the double click and the right-click
/// entries of a user-built row, the button sheet that makes or changes a button, and the delete with the
/// selection that follows it. Every answer comes from the pure rules (`ButtonRowRule`, `ButtonSheetState`,
/// `ListSelectionRule`); the draft makes each change, and the session redraws the tab. Main thread only.
extension FunctionsSettingsViewController {
    /// New Button…: opens the sheet for a new button on the kind this run last added, else Open App.
    @objc func newButtonPressed() {
        guard session.draft.listModel != nil, !session.isReadOnly else { return }
        let kind = ButtonSheetState.startingType(lastAdded: session.lastAddedButtonType)
        openSheet(draft: ButtonDraft(type: kind), mode: .new, editedID: nil, origin: nil)
    }

    /// Edit…: edits the item the list used last holds selected, which is the same as the entry of its menu.
    @objc func editButtonPressed() {
        guard let row = controls.pane(for: lastUsedList).selectedIndex else { return }
        editRow(in: lastUsedList, at: row)
    }

    /// Opens the edit sheet for the item the row `row` of `list` stands for, when the rules let the builder change it.
    /// The double click, the right-click entry and the Edit... button all come here, so they answer alike.
    func editRow(in list: FunctionsDropList, at row: Int) {
        guard let item = rowItem(in: list, at: row),
            ButtonRowRule.answer(for: item, isReadOnly: session.isReadOnly).canEdit,
            let draft = ButtonDraft(editing: item)
        else { return }
        let origin = ButtonSheetOrigin(list: list, rowID: item.id)
        openSheet(
            draft: draft, mode: .edit(groups: groupCount(of: item.id)), editedID: item.id, origin: origin)
    }

    /// Delete Button… of a right-click entry: the alert asks on the Settings window, and the button leaves every group
    /// and Hidden when Delete is pressed.
    func deleteRow(in list: FunctionsDropList, at row: Int) {
        guard let window = view.window, let item = rowItem(in: list, at: row),
            ButtonRowRule.answer(for: item, isReadOnly: session.isReadOnly).showsEntries
        else { return }
        let origin = ButtonSheetOrigin(list: list, rowID: item.id)
        ButtonDeleteAlert.present(for: item.title, on: window) { [weak self] in
            self?.deleteAndSelect(id: item.id, origin: origin)
        }
    }

    /// The entries of a right-click menu for a builder button: Edit Button… and Delete Button…, behind a separator. A row
    /// with no entry the builder may use (a built-in, a file-only item, a Run Script button in this build, or a read-only
    /// tab) gets none.
    func builderMenuItems(in list: FunctionsDropList, at row: Int) -> [FunctionsContextItem] {
        let answer = ButtonRowRule.answer(for: rowItem(in: list, at: row), isReadOnly: session.isReadOnly)
        guard answer.showsEntries else { return [] }
        return [
            .separator,
            FunctionsContextItem(title: ButtonSheetWords.editMenuTitle, isEnabled: true) { [weak self] in
                self?.editRow(in: list, at: row)
            },
            FunctionsContextItem(title: ButtonSheetWords.deleteButtonTitle, isEnabled: true) { [weak self] in
                self?.deleteRow(in: list, at: row)
            }
        ]
    }

    /// Keeps New Button… and Edit… in step with the rules: New Button… is on while the lists are loaded and writable, and
    /// Edit… follows the item the list used last holds selected, with its tooltip and its accessible name.
    func refreshBuilderButtons() {
        let readOnly = session.isReadOnly
        controls.newButton.isEnabled = session.draft.listModel != nil && !readOnly
        let answer = ButtonRowRule.answer(for: selectedItem(in: lastUsedList), isReadOnly: readOnly)
        controls.editButton.isEnabled = answer.canEdit
        controls.editButton.toolTip = answer.editTooltip
        controls.editButton.setAccessibilityLabel(answer.editTooltip ?? "Edit")
    }

    /// Closes the open sheet without a change when its rule answers that the tab is read-only, which is when Edit Bar
    /// holds the file or the config cannot be used. The rule's `closes` answer decides; the tab only asks.
    func closeSheetIfReadOnly() {
        guard let sheet = buttonSheet, sheet.currentState.closes else { return }
        sheet.dismiss()
    }

    /// Opens the button sheet over the tab's window with `draft`, in `mode`. The sheet applies its draft to the tab on Add
    /// or OK, and asks the tab to delete on Delete. Nothing opens while another sheet is open.
    private func openSheet(
        draft: ButtonDraft, mode: ButtonSheetMode, editedID: String?, origin: ButtonSheetOrigin?
    ) {
        guard buttonSheet == nil, let window = view.window else { return }
        let look = session.draft.session?.resultingConfig.appearance ?? Appearance.defaults
        let sheet = ButtonSheetController(
            draft: draft, mode: mode, editedID: editedID, look: look,
            onConfirm: { [weak self] draft, width in
                self?.confirm(draft, width: width, editedID: editedID) ?? .refused(note: nil)
            },
            onDelete: { [weak self] in
                guard let editedID else { return }
                self?.deleteAndSelect(id: editedID, origin: origin)
            },
            onClose: { [weak self] in
                self?.buttonSheet = nil
            },
            isTabReadOnly: { [session] in session.isReadOnly },
            importPicture: { [session] url, itemID in
                session.draft.importPicture(fileAt: url, forItem: itemID)
            },
            pictureIsMissing: { [session] name in session.draft.pictureIsMissing(name) },
            scripts: scripts,
            pendingPicture: { [session] name in session.draft.pickedPicture(named: name) })
        buttonSheet = sheet
        sheet.present(on: window)
    }

    /// Applies the sheet's draft to the tab: a new button is added after the Displayed row that is selected,
    /// and an edit changes every copy of its id. The tab refuses what it cannot take, and the sheet keeps
    /// open with the note.
    private func confirm(_ draft: ButtonDraft, width: ButtonWidth, editedID: String?) -> ButtonSheetResult {
        guard !session.isReadOnly else { return .refused(note: nil) }
        guard let editedID else {
            return addNewButton(draft, width: width)
        }
        guard session.draft.replaceButton(editedID, with: draft, width: width) else {
            return .refused(note: EditRefusalNote.text(for: .unknownItem))
        }
        return .applied
    }

    /// Adds the new button and selects its row: in Displayed when it fits the bar, or in Hidden when the bar
    /// is full. The kind is remembered for the next sheet of this run.
    private func addNewButton(_ draft: ButtonDraft, width: ButtonWidth) -> ButtonSheetResult {
        guard !session.isReadOnly else { return .refused(note: nil) }
        switch session.draft.addButton(draft, after: selectedDisplayedID(), width: width) {
        case .shown(let id)?:
            session.buttonAdded(draft.type)
            select(id: id, in: .displayed)
            return .applied
        case .hidden(let id)?:
            session.buttonAdded(draft.type)
            select(id: id, in: .hidden)
            return .applied
        case .notEditable?, .refused?, nil:
            return .refused(note: session.draft.message)
        }
    }

    /// Deletes every copy of `id`, then selects the row that followed it in the list it was opened from, or the one before
    /// when none followed. The selection follows the rule of Core, which skips the pinned group switch row.
    private func deleteAndSelect(id: String, origin: ButtonSheetOrigin?) {
        guard !session.isReadOnly else { return }
        let before = origin.map { selectableRows(of: $0.list) } ?? []
        guard session.draft.deleteButton(id) else { return }
        guard let origin,
            let selected = before.firstIndex(where: { $0.id == origin.rowID }),
            let index = ListSelectionRule.indexAfterRemoving(id: id, selected: selected, in: before)
        else { return }
        let after = selectableRows(of: origin.list)
        guard after.indices.contains(index) else { return }
        controls.pane(for: origin.list).selectRow(id: after[index].id)
        lastUsedList = origin.list
        refreshSelectionState()
    }

    /// Selects the row of `id` in `list`, and makes `list` the one Edit... follows.
    func select(id: String, in list: FunctionsDropList) {
        guard selectableRows(of: list).contains(where: { $0.id == id }) else { return }
        controls.pane(for: list).selectRow(id: id)
        lastUsedList = list
        refreshSelectionState()
    }

    /// The item and entry rows of `list` as the selection rule reads them: the rows of the model for Displayed, and
    /// the entries of the Hidden list as it is drawn now for Hidden, so headings and messages are left out. Empty
    /// while no draft is loaded.
    private func selectableRows(of list: FunctionsDropList) -> [FunctionsRow] {
        switch list {
        case .displayed:
            return session.draft.listModel?.displayed ?? []
        case .hidden:
            return currentHiddenList()?.rows.map(FunctionsPaneRow.functionsRow(for:)) ?? []
        }
    }

    /// The item the row `row` of `list` stands for, or nil when no draft is loaded or the row is no item: the
    /// pinned group switch, a heading, a message, or an installed app, which is not an item of the bar yet.
    private func rowItem(in list: FunctionsDropList, at row: Int) -> BarItem? {
        guard let edit = session.draft.session else { return nil }
        let index: Int? = list == .displayed ? row : hiddenInventoryIndex(atRow: row)
        return ButtonRowRule.selectedItem(in: list, index: index, session: edit)
    }

    /// The item the selected row of `list` stands for, or nil when that list holds no selection.
    private func selectedItem(in list: FunctionsDropList) -> BarItem? {
        guard let row = controls.pane(for: list).selectedIndex else { return nil }
        return rowItem(in: list, at: row)
    }

    /// The number of groups of the config that hold a user-built copy of `id`, counted by the copies caption.
    private func groupCount(of id: String) -> Int {
        guard let config = session.draft.session?.resultingConfig else { return 0 }
        return config.groups.filter { group in
            (config.items(for: group.id) ?? []).contains { $0.id == id && ButtonEditability.isEditable($0) }
        }.count
    }
}
