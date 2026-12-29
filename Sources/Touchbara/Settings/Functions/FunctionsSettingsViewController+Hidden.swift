import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The Hidden list of the Functions tab: its headings, entries and messages for the search text, the search box that
/// filters it, and Show for its entries, installed apps included. Every answer comes from the
/// pure rules of Core (`HiddenDisplay`, `HiddenReturn` and `HiddenSelection`) and from the session, and this file only
/// sets what they answer. Main thread only.
extension FunctionsSettingsViewController {
    /// Connects the search box and Command-F to the tab.
    func wireHiddenSearch() {
        controls.search.onTextChange = { [weak self] text in
            self?.hiddenQueryChanged(to: text)
        }
        controls.search.onReturn = { [weak self] in
            self?.searchReturnPressed()
        }
        controls.search.onDownArrow = { [weak self] in
            self?.controls.hidden.focus()
        }
        controls.search.onEditingChange = { [weak self] isEditing in
            self?.searchEditingChanged(isEditing)
        }
        controls.findButton.target = self
        controls.findButton.action = #selector(focusHiddenSearch)
    }

    /// The Hidden list as it is drawn for the search text now, or nil while no draft is loaded.
    func currentHiddenList() -> HiddenList? {
        session.hiddenList(query: hiddenQuery)
    }

    /// The entry the Hidden list holds selected, or nil when no entry is selected. A heading or a message is never
    /// the selection, so it never gives an entry here.
    var selectedHiddenEntry: HiddenRow? {
        hiddenEntry(withID: controls.hidden.selectedRowID)
    }

    /// The entry of the Hidden row at `row`, or nil for a heading, a message or a row that is no entry.
    func hiddenEntry(atRow row: Int) -> HiddenRow? {
        hiddenEntry(withID: controls.hidden.rowID(atRow: row))
    }

    /// The index in the inventory of the entry drawn at `row`, or nil for a heading, a message or an installed app.
    func hiddenInventoryIndex(atRow row: Int) -> Int? {
        hiddenEntry(atRow: row).flatMap(Self.inventoryIndex(of:))
    }

    /// The index in the inventory of `entry`, or nil for an installed app, which the inventory does not hold yet.
    static func inventoryIndex(of entry: HiddenRow) -> Int? {
        if case .inventory(let index) = entry.source {
            return index
        }
        return nil
    }

    /// Whether `entry` is an installed app, which Show places as a new Open App button.
    static func isInstalled(_ entry: HiddenRow) -> Bool {
        if case .installed = entry.source {
            return true
        }
        return false
    }

    /// Whether `entry` is an app button of an installed app's block, which Show places as a new button of that app.
    static func isAppCommand(_ entry: HiddenRow) -> Bool {
        if case .appCommand = entry.source {
            return true
        }
        return false
    }

    /// The entry of the Hidden list drawn for the search text with `id`, or nil when none has it or no id is given.
    private func hiddenEntry(withID id: String?) -> HiddenRow? {
        guard let id else { return nil }
        return currentHiddenList()?.rows.first { $0.id == id }
    }

    /// Draws the Hidden list for the search text: its headings, entries and messages, and the search box,
    /// which is disabled with the lists. While the search has text and no row is selected, the first match
    /// is selected.
    func refreshHidden(isEnabled: Bool) {
        controls.hidden.update(
            rows: FunctionsPaneRow.hidden(session.hiddenDisplayRows(query: hiddenQuery) ?? []),
            isEnabled: isEnabled)
        controls.search.isEnabled = isEnabled
        if isEnabled, !hiddenQuery.isEmpty, controls.hidden.selectedRowID == nil {
            controls.hidden.selectFirstEntry()
        }
    }

    /// The search text changed: the list is filtered, the first match is selected, and the tab is drawn
    /// again. A cleared search keeps the selection it has.
    private func hiddenQueryChanged(to text: String) {
        hiddenQuery = text
        refresh()
        guard !text.isEmpty else { return }
        controls.hidden.selectFirstEntry()
        refreshSelectionState()
    }

    /// Return in the search box places the selected match, as Show does, and never saves. With no match
    /// it does nothing.
    func searchReturnPressed() {
        guard let list = currentHiddenList(),
            case .show(let id) = HiddenReturn.answer(
                query: hiddenQuery, selected: controls.hidden.selectedRowID, rows: list.rows),
            let entry = list.rows.first(where: { $0.id == id })
        else { return }
        showHiddenEntry(entry, in: list)
    }

    /// The search box started or ended editing. While it is edited, Return goes to the box and not to Save, which is
    /// the window's default button, so Return in the search box never saves.
    private func searchEditingChanged(_ isEditing: Bool) {
        controls.saveButton.keyEquivalent = isEditing ? "" : "\r"
    }

    /// Command-F: the search box takes the keyboard focus while the tab is shown.
    @objc func focusHiddenSearch() {
        controls.search.window?.makeFirstResponder(controls.search)
    }

    /// Places the entry on the shown group after the Displayed row that is selected, as Show does, and then selects the
    /// entry that followed it in `list`. A placed installed app or app button is selected in Displayed, as a
    /// new button is.
    /// A Show that is refused, such as one on a full bar, leaves the entry in Hidden where it is.
    func showHiddenEntry(_ entry: HiddenRow, in list: HiddenList) {
        let after = selectedDisplayedID()
        let next = HiddenSelection.afterShowing(entry.id, in: list.rows)
        let shown: Bool
        switch entry.source {
        case .inventory(let index):
            shown = session.draft.show(inventoryIndex: index, after: after)
            if shown, list.appBlocks.contains(where: { $0.rows.contains(entry) }) {
                select(id: entry.id, in: .displayed)
            }
        case .installed(let app):
            let placed = session.draft.showInstalledApp(app, after: after, width: builderWidth(for: app))
            shown = selectPlacedButton(placed)
        case .appCommand(let id):
            shown = selectPlacedButton(session.draft.showAppCommand(id: id, after: after))
        }
        if shown, let next {
            controls.hidden.selectRow(id: next)
            refreshSelectionState()
        }
    }

    /// Shows the installed app row `id` of the Hidden list as a new Open App button at place `index` on the shown
    /// group, at the width the builder gives it, as a drop of an inventory row does. The selection does not
    /// move: a drop selects nothing, while Show selects the new row. Returns false when the list no longer
    /// draws the row, or when the draft refuses the app, such as on a full bar.
    func showInstalledRow(id: String, at index: Int) -> Bool {
        guard let entry = hiddenEntry(withID: id), case .installed(let app) = entry.source else {
            return false
        }
        return session.draft.showInstalledApp(app, at: index, width: builderWidth(for: app)) != nil
    }

    /// Selects in Displayed the row of the button an installed app was placed as, the way a new builder button selects
    /// its row (`addNewButton`). Returns false when the draft refused the app, which is when `placed` is nil.
    private func selectPlacedButton(_ placed: String?) -> Bool {
        guard let placed else { return false }
        select(id: placed, in: .displayed)
        return true
    }

    /// Clears the search text, as a change of the shown group and leaving the tab do. Nothing is drawn
    /// here: the change that calls this redraws the list.
    func resetHiddenSearch() {
        hiddenQuery = ""
        controls.search.stringValue = ""
    }

    /// The width the builder gives the Open App button of `app`. The icon width comes from the
    /// icon the button draws, which is the app's own icon and does not depend on the width the button is given, so a
    /// placeholder width is enough to ask for it.
    private func builderWidth(for app: InstalledAppEntry) -> ButtonWidth {
        let sample = InstalledAppButton.item(for: app, takenIDs: [], width: .fixed(0))
        let iconWidth = ButtonIcon.resolve(for: sample, pictures: nil).image?.size.width ?? 0
        return BuilderWidthMeasure.width(iconWidth: iconWidth)
    }
}
