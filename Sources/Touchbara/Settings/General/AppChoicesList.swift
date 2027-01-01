import AppKit
import TouchbaraCore
import UniformTypeIdentifiers

/// The list "Apps with their own view" of the Bar block: a view-based table with one row for each app whose view on the
/// bar is its own choice. A row shows the app's icon and name, the pop-up of the views the app can show, and the button
/// that removes the choice. The list holds its picks and removals in a draft until Save writes them in one save, and
/// Cancel drops them. The rows come from the host's `AppChoicesModel`, which the draft is rebased on after every change
/// of the bar and after every save, so the list shows what the bar acts on. Main thread only.
final class AppChoicesList: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    /// The height of the box: three rows of 28 pt and its 2 pt border, in every state, so the box never resizes.
    static let boxHeight: CGFloat = 86
    /// The height of one row, in points.
    static let rowHeight: CGFloat = 28
    /// The space between the heading and the box, in points.
    private static let headingGap: CGFloat = 6
    /// The space between the box and the button row under it, and between the two buttons, in points.
    private static let buttonGap: CGFloat = 8
    /// The space at the left and right of the text in the empty box, in points.
    private static let emptyInset: CGFloat = 12
    /// The width of the pop-up of a row, in points: wide enough for the longest item a preset app has, "Chrome buttons
    /// (normal)", with its icon and its arrow, and a few points to spare.
    static let popUpWidth: CGFloat = 224
    /// The space at the left and right of a row, and between the parts of a row: 8 pt.
    private static let inset: CGFloat = 8

    /// What the rows are read from and what Save writes through.
    private let host: BarSettingsHost
    /// The block the list sits in: its heading, the box with the table and the empty text, and under the box the caption
    /// and the two buttons. The Bar block places it.
    let view = NSView()
    /// The table of the rows, in the box.
    private let table = NSTableView()
    /// The text the box shows in place of the rows when no app has a choice of its own.
    private let emptyLabel = NSTextField(wrappingLabelWithString: AppChoicesModel.emptyText)
    /// The line under the box: the count of held changes, and the last save's line after it while a stop stands.
    private let caption = NSTextField(labelWithString: "")
    /// Drops every held change. It is enabled while a change is held, and it has no key.
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)
    /// Writes the held changes. It is enabled while a change is held, and it answers Return only then.
    private let saveButton = NSButton(title: "Save", target: nil, action: nil)
    /// The saved rows of the file with the changes held for them. Nothing is written until Save.
    private var draft: AppChoicesDraft
    /// The rows the table shows, in the order of the table, each with the change held for it.
    private var rows: [AppChoicesDraftRow] = []
    /// What the last save left under the list: the line of a save that did not finish, and the stop it leaves for the
    /// next quit or leave. The stop and its line stay until a save writes the file, so a pick, a removal, Cancel and a
    /// rebase do not clear them.
    private var lastSave = AppChoicesLastSave()
    /// The control the focus goes to when Save leaves no row to focus: the first control after the list, which is the
    /// Go back timer pop-up. The Bar block sets it.
    weak var controlAfterList: NSView?
    /// True while the list writes its save. The bar reports the write to its observers from inside it, so the observer's
    /// read is skipped then, and the list reads its rows once the save ends.
    private var isWriting = false

    /// Builds the list over `host`, with the saved rows as the draft's base. The Bar block fills it with `reload`.
    init(host: BarSettingsHost) {
        self.host = host
        draft = AppChoicesDraft(model: host.appChoices())
        super.init()
        configureTable()
        buildView()
        configureButtons()
    }

    /// Rebases the draft on the saved rows as the host reads them now, keeps the held changes, and shows the rows. The
    /// Bar block calls it when the tab appears and after each change of the bar. It does nothing while the list writes
    /// its own save, since that save reads the rows when it ends. A rebase leaves a standing stop and its line as they
    /// are.
    func reload() {
        guard !isWriting else { return }
        draft.rebase(onto: host.appChoices())
        apply()
    }

    /// True while a change is held and Save has not written it, or while a save that did not finish stands for the next
    /// quit or leave. Leaving or quitting has to ask when this is true.
    var hasHeldChanges: Bool {
        lastSave.holdsChanges(heldCount: draft.changeCount)
    }

    /// The line the last save left when it did not finish, which says why the changes are not in the file, or nil.
    var lastSaveLine: String? {
        lastSave.line
    }

    /// Sets the table's look: no header, rows of 28 pt with no selection and no stripes, and one column that fills the
    /// box.
    private func configureTable() {
        table.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("apps")))
        table.headerView = nil
        // The plain style adds no padding around the rows, which the default style adds above and below them, so the
        // first row would sit 10 pt down and the last one would be cut at the box.
        table.style = .plain
        table.rowHeight = Self.rowHeight
        table.intercellSpacing = NSSize(width: 0, height: 0)
        table.selectionHighlightStyle = .none
        table.usesAlternatingRowBackgroundColors = false
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityLabel(AppChoicesModel.heading)
    }

    /// Builds the block: the heading in the controls column, the bordered box of the table below it with the empty text
    /// centred in the box while it has no row, and under the box the caption and the two buttons, which sit at the
    /// bottom of the block.
    private func buildView() {
        let heading = NSTextField(labelWithString: AppChoicesModel.heading)
        heading.font = NSFont.systemFont(ofSize: 13)
        heading.textColor = .labelColor
        let box = NSScrollView()
        box.documentView = table
        box.hasVerticalScroller = true
        box.autohidesScrollers = true
        box.borderType = .bezelBorder
        emptyLabel.alignment = .center
        emptyLabel.textColor = .secondaryLabelColor
        caption.font = NSFont.systemFont(ofSize: 11)
        caption.textColor = .secondaryLabelColor
        caption.lineBreakMode = .byTruncatingTail
        caption.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for part in [heading, box, emptyLabel, caption, cancelButton, saveButton] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(part)
        }
        NSLayoutConstraint.activate([
            heading.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            heading.topAnchor.constraint(equalTo: view.topAnchor),
            box.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: Self.headingGap),
            box.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            box.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            box.heightAnchor.constraint(equalToConstant: Self.boxHeight),
            saveButton.topAnchor.constraint(equalTo: box.bottomAnchor, constant: Self.buttonGap),
            saveButton.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            saveButton.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            cancelButton.trailingAnchor.constraint(
                equalTo: saveButton.leadingAnchor, constant: -Self.buttonGap),
            cancelButton.centerYAnchor.constraint(equalTo: saveButton.centerYAnchor),
            caption.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            caption.centerYAnchor.constraint(equalTo: saveButton.centerYAnchor),
            caption.trailingAnchor.constraint(
                lessThanOrEqualTo: cancelButton.leadingAnchor, constant: -Self.buttonGap),
            // The text is pinned to both sides of the box, so that it has a width to wrap into: a label held only by
            // "at most" and "at least" constraints collapses to no width and draws nothing.
            emptyLabel.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: Self.emptyInset),
            emptyLabel.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -Self.emptyInset),
            emptyLabel.centerYAnchor.constraint(equalTo: box.centerYAnchor)
        ])
    }

    /// Wires the buttons to the list. Both start disabled, since no change is held when the list is built.
    private func configureButtons() {
        cancelButton.target = self
        cancelButton.action = #selector(cancelPressed(_:))
        saveButton.target = self
        saveButton.action = #selector(savePressed(_:))
        updateButtons()
    }

    // MARK: - Table

    func numberOfRows(in tableView: NSTableView) -> Int {
        rows.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let reused =
            tableView.makeView(withIdentifier: AppChoiceCell.identifier, owner: self) as? AppChoiceCell
        let cell = reused ?? makeCell()
        cell.configure(rows[row])
        return cell
    }

    /// A new row cell, with the list as the target of its pop-up and of its remove button.
    private func makeCell() -> AppChoiceCell {
        let cell = AppChoiceCell()
        cell.popUp.target = self
        cell.popUp.action = #selector(popUpPicked(_:))
        cell.removeButton.target = self
        cell.removeButton.action = #selector(removePressed(_:))
        return cell
    }

    /// A pick in a row's pop-up holds the view for the row's app. Nothing is written until Save. A pick that holds a
    /// removal while the pop-up has the focus moves the focus to the row's restore button, since a disabled pop-up
    /// gives its focus up.
    @objc private func popUpPicked(_ popUp: NSPopUpButton) {
        guard let cell = popUp.superview as? AppChoiceCell,
            let picked = popUp.selectedItem?.representedObject as? GroupID
        else {
            return
        }
        let bundleID = cell.bundleID
        let popUpHadFocus = table.window?.firstResponder === popUp
        change { draft.pick(picked, for: bundleID) }
        // A held removal disables the pop-up, and AppKit then moves the focus from it to the list's table. A keyboard
        // user keeps their place on the row's restore button instead.
        if popUpHadFocus, cell.showsRestore {
            table.window?.makeFirstResponder(cell.removeButton)
        }
    }

    /// The remove button of a row holds the removal of the app's own choice, and the restore that the button becomes
    /// for a held removal drops that one change, so the row shows its saved choice again.
    @objc private func removePressed(_ button: NSButton) {
        guard let cell = button.superview as? AppChoiceCell else {
            return
        }
        let bundleID = cell.bundleID
        if cell.showsRestore {
            change { draft.restore(bundleID) }
        } else {
            change { draft.remove(bundleID) }
        }
    }

    @objc private func cancelPressed(_ button: NSButton) {
        cancel()
    }

    @objc private func savePressed(_ button: NSButton) {
        save()
    }

    /// Holds one change in the draft and shows it. Nothing is written, and no row leaves the table until Save, so a row
    /// with a held removal stays where it is, dimmed, with its restore button. A standing stop stays as it is.
    private func change(_ hold: () -> Void) {
        hold()
        apply()
    }

    /// Writes the held changes in one save through the host, and shows what came of it. A save that did not write the
    /// file shows its line under the list and leaves a stop for the next quit or leave: a refused save keeps its
    /// changes held, and a save the owner keeps in memory clears them, since the views are then in use for the run. An
    /// unchanged answer leaves a standing stop as it is. Any other answer clears the held changes, and the rows show
    /// what the file now holds. When Save removes the row that had the focus, the focus moves on from it. With nothing
    /// held, Save answers false while a stop stands and leaves it standing, so the quit or leave that asked stops and
    /// the next one asks again. Returns true only when no stop stands afterwards, even when the rebase dropped every
    /// change.
    @discardableResult
    func save() -> Bool {
        guard draft.changeCount > 0 else {
            return lastSave.letsQuitOrLeaveGoOn
        }
        let focused = focusedRow
        isWriting = true
        let outcome = host.saveAppChoices(draft.changes)
        isWriting = false
        draft.finish(outcome)
        draft.rebase(onto: host.appChoices())
        lastSave.saveEnded(AppChoicesSaveReport(outcome: outcome))
        let applied = apply()
        if case .removed(let removed) = applied, let focused, removed.contains(focused) {
            focusAfterRemoval(of: AppChoiceListFocus.index(of: focused, afterRemoving: removed))
        }
        return lastSave.letsQuitOrLeaveGoOn
    }

    /// Drops every held change, so the rows show the file again. This is Cancel, and the leave question's Discard. A
    /// standing stop and its line stay, since the change they are about is still only in memory.
    func cancel() {
        draft.cancelAll()
        apply()
    }

    /// Shows the draft's rows: rows that only left fade out, and any other change reloads the table. The rows are set
    /// before the table is told, since the table asks for them then. Returns what changed.
    @discardableResult
    private func apply() -> AppChoiceListChange {
        let shown = draft.rows
        let applied = AppChoiceListChange.between(
            shown: rows.map(\.row.bundleID), current: shown.map(\.row.bundleID))
        rows = shown
        switch applied {
        case .unchanged:
            refreshVisibleRows()
        case .removed(let indexes):
            let options: NSTableView.AnimationOptions = reduceMotion ? [] : .effectFade
            table.removeRows(at: indexes, withAnimation: options)
            refreshVisibleRows()
        case .reloaded:
            table.reloadData()
        }
        emptyLabel.isHidden = !rows.isEmpty
        updateButtons()
        return applied
    }

    /// Shows the caption and enables the buttons for the held changes. The caption is the count of them while any is
    /// held, with the line of a standing stop after it. Save is the default button only while it is enabled.
    private func updateButtons() {
        let held = draft.changeCount > 0
        cancelButton.isEnabled = held
        saveButton.isEnabled = held
        saveButton.keyEquivalent = held ? "\r" : ""
        caption.stringValue = lastSave.caption(changeWords: draft.notSavedWords)
    }

    /// Shows the current rows in the cells on screen, each cell by its app, so that a row whose app was installed or
    /// whose held change moved reads the new words.
    private func refreshVisibleRows() {
        for index in 0..<table.numberOfRows {
            guard let cell = table.view(atColumn: 0, row: index, makeIfNecessary: false) as? AppChoiceCell,
                let row = rows.first(where: { $0.row.bundleID == cell.bundleID })
            else {
                continue
            }
            cell.configure(row)
        }
    }

    /// The row whose control has the focus, or nil when the focus is not on a row.
    private var focusedRow: Int? {
        var responder = table.window?.firstResponder as? NSView
        while let current = responder {
            if let cell = current as? AppChoiceCell {
                let index = table.row(for: cell)
                return index >= 0 ? index : nil
            }
            responder = current.superview
        }
        return nil
    }

    /// Moves the focus after the focused row left. `removed` is the index that row has in the list that is left: the
    /// index of the row that moved up into its place. The focus goes to that row's pop-up, or to the pop-up of the row
    /// before it when the row was the last, and to the control after the list when no row is left.
    private func focusAfterRemoval(of removed: Int) {
        let next = AppChoiceListFocus.row(afterRemoving: removed, rowsLeft: rows.count)
        if let next, let cell = table.view(atColumn: 0, row: next, makeIfNecessary: true) as? AppChoiceCell {
            table.window?.makeFirstResponder(cell.popUp)
        } else if let control = controlAfterList {
            table.window?.makeFirstResponder(control)
        }
    }

    /// Whether the user asked for less motion, in which case a removed row leaves at once.
    private var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }
}

/// One row of the list: the app's icon, its name, the pop-up of its views and the button that removes its choice, or
/// restores it while the row holds a removal.
final class AppChoiceCell: NSTableCellView {
    /// The identifier the table reuses its row cells by.
    static let identifier = NSUserInterfaceItemIdentifier("AppChoiceCell")
    /// The opacity of the icon of a row whose held change removes the app's choice, so the icon reads as secondary.
    private static let removedIconAlpha: CGFloat = 0.5
    /// The bundle id of the app the row is for. The actions read it, since a cell is reused for other rows.
    private(set) var bundleID = ""
    /// True while the remove button restores the app's choice, which is while the row holds a removal.
    private(set) var showsRestore = false
    /// The pop-up of the views the app can show: its groups, then its own buttons when it has a preset.
    let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The button that removes the app's own choice, or restores it while the row holds a removal.
    let removeButton = NSButton(title: "", target: nil, action: nil)
    /// The name of the app, with "(not installed)" after it when the app is not installed.
    private let nameField = NSTextField(labelWithString: "")
    /// The icon of the app, which is decorative to the accessibility.
    private let iconView = NSImageView()
    /// The items the pop-up shows now, and the icon path of the app they were built with, so the pop-up is rebuilt only
    /// when either changes.
    private var shownItems: [ViewMenuItem] = []
    private var shownIconPath: String?

    /// Builds the cell with its parts laid out in one row of 28 pt.
    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        build()
    }

    required init?(coder: NSCoder) {
        fatalError("AppChoiceCell is created in code only")
    }

    /// Shows `row`: its app's icon and name, the pop-up with the view the row shows selected, and the remove button. A
    /// held removal dims the icon and the name, disables the pop-up, and turns the remove button into the restore.
    func configure(_ row: AppChoicesDraftRow) {
        let app = row.row
        bundleID = app.bundleID
        nameField.stringValue = app.label
        nameField.toolTip = app.label
        nameField.textColor = app.isInstalled && !row.isRemoved ? .labelColor : .secondaryLabelColor
        let icon = Self.icon(path: app.iconPath)
        iconView.image = icon
        iconView.alphaValue = row.isRemoved ? Self.removedIconAlpha : 1
        if app.items != shownItems || app.iconPath != shownIconPath {
            rebuildPopUp(app.items, appIcon: icon)
            shownIconPath = app.iconPath
        }
        popUp.isEnabled = !row.isRemoved
        selectChoice(row.shownChoice)
        popUp.setAccessibilityLabel(app.popUpAccessibleName)
        showsRestore = row.isRemoved
        configureRemoveButton(for: row)
    }

    /// The remove button of a row: the minus with the words that remove the choice, or, for a held removal, the restore
    /// with the words "Keep <name>'s view", which drops that one change.
    private func configureRemoveButton(for row: AppChoicesDraftRow) {
        let app = row.row
        if row.isRemoved {
            removeButton.image = GroupSymbolImage.template(
                named: "arrow.uturn.backward.circle", pointSize: 14, description: "Keep")
            removeButton.toolTip = "Keep \(app.name)'s view"
            removeButton.setAccessibilityLabel("Keep \(app.name)'s view")
        } else {
            removeButton.image = GroupSymbolImage.template(
                named: "minus.circle", pointSize: 14, description: "Remove")
            removeButton.toolTip = app.removeTooltip
            removeButton.setAccessibilityLabel(app.removeAccessibleName)
        }
    }

    /// The icon of an installed app, drawn from its bundle, or the generic application icon when the app is not
    /// installed, at the size of a row's icon.
    static func icon(path: String?) -> NSImage {
        let workspace = NSWorkspace.shared
        let image = path.map { workspace.icon(forFile: $0) } ?? workspace.icon(for: .application)
        image.size = NSSize(width: 16, height: 16)
        return image
    }

    /// Lists the items in the model's order, with their menu titles. The app's own buttons come after a separator, and
    /// carry the app's icon. A greyed item stays in the list, disabled, with its reason in its title. The items are menu
    /// items, not `addItem(withTitle:)`, which would drop a second item with the same title. The menu does not enable its
    /// items itself, so a greyed item stays greyed.
    private func rebuildPopUp(_ items: [ViewMenuItem], appIcon: NSImage) {
        popUp.removeAllItems()
        popUp.menu?.autoenablesItems = false
        for (index, item) in items.enumerated() {
            let isAppView = item.view == .appView
            if isAppView, index > 0 {
                popUp.menu?.addItem(NSMenuItem.separator())
            }
            let menuItem = NSMenuItem(title: item.menuTitle, action: nil, keyEquivalent: "")
            menuItem.isEnabled = !item.isDisabled
            menuItem.image =
                isAppView
                ? appIcon
                : GroupSymbolImage.firstTemplate(
                    among: item.symbolCandidates, pointSize: 14, description: item.title)
            menuItem.representedObject = item.view
            popUp.menu?.addItem(menuItem)
        }
        shownItems = items
    }

    /// Selects the item of the pop-up whose view is the row's shown choice.
    private func selectChoice(_ choice: GroupID) {
        if let index = popUp.itemArray.firstIndex(where: { ($0.representedObject as? GroupID) == choice }) {
            popUp.selectItem(at: index)
        }
    }

    /// Places the parts: the icon, the name that takes the spare width and truncates, the pop-up of a fixed width, and
    /// the remove button in a 22 pt hit area, with 8 pt between the parts and at both ends.
    private func build() {
        for part in [iconView, nameField, popUp, removeButton] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            addSubview(part)
        }
        iconView.setAccessibilityElement(false)
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        removeButton.isBordered = false
        removeButton.imagePosition = .imageOnly
        removeButton.contentTintColor = .secondaryLabelColor
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
            nameField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            nameField.centerYAnchor.constraint(equalTo: centerYAnchor),
            nameField.trailingAnchor.constraint(lessThanOrEqualTo: popUp.leadingAnchor, constant: -8),
            popUp.centerYAnchor.constraint(equalTo: centerYAnchor),
            popUp.widthAnchor.constraint(equalToConstant: AppChoicesList.popUpWidth),
            popUp.trailingAnchor.constraint(equalTo: removeButton.leadingAnchor, constant: -8),
            removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            removeButton.widthAnchor.constraint(equalToConstant: 22),
            removeButton.heightAnchor.constraint(equalToConstant: 22)
        ])
    }
}
