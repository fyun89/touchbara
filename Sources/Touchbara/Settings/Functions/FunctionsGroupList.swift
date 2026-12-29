import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The Groups column of the Functions tab: the header "Groups", the source list of the groups in order, and the row of
/// group controls under the list (`FunctionsGroupFooter`), which fills the strip the column reserves, so that nothing
/// moves. A name is renamed in its row (`GroupNameEditor`), and an icon is chosen in a popover (`GroupSymbolPopover`).
/// The list changes no group itself: a choice, a drop, a key, a committed name and a chosen icon go out through
/// closures. Main thread only.
final class FunctionsGroupList: NSView {
    /// The width of the whole column, in points.
    static let width: CGFloat = 170

    /// The height of the row of group controls under the list, in points, which the footer fills.
    static let reservedFooterHeight: CGFloat = 24

    /// The pasteboard type a group row drag writes and reads. It names this list, so a drag of a row from another
    /// Functions list is never read as a group.
    private static let pasteboardType = NSPasteboard.PasteboardType("com.touchbara.functions-group-row")

    /// The gap between the header and the list, in points.
    private static let headerGap: CGFloat = 6

    /// The height the list takes when nothing outside the column sets the height of the whole column, in points.
    private static let naturalListHeight: CGFloat = 250

    /// The size and weight of the header, the same look as the headers of the two list panes beside the column.
    private static let headerFont = NSFont.boldSystemFont(ofSize: 13)

    /// The alpha of the list while the tab shows it read-only, so it looks inert.
    private static let dimmedAlpha: CGFloat = 0.5

    /// Called when the user chooses a group (not for programmatic changes).
    var onSelect: ((GroupID) -> Void)?

    /// Called when the add control is pressed. The list adds no group itself.
    var onAdd: (() -> Void)?

    /// Called for a command the reader asks of the selected group: Remove, from the Delete key or the minus control,
    /// and Move Up or Move Down, from Option-Command with the Up and Down arrow keys. Rename is not sent here: the list
    /// opens the name of the group itself (`beginRename(of:)`).
    var onCommand: ((GroupListCommand, GroupID) -> Void)?

    /// Called when a Restore entry of the action menu is picked, with the id of the prebuilt group it puts back.
    var onRestore: ((GroupID) -> Void)?

    /// Called when a group is dropped at a new place: the group, and the index it ends up at among all groups.
    var onMove: ((GroupID, Int) -> Void)?

    /// Called when a name is committed in the list and the group may take it: the group, and its cleaned name. The
    /// list shows the group with its old name until the tab shows the new one.
    var onRename: ((GroupID, String) -> Void)?

    /// Called when a symbol is chosen in the icon popover: the group the popover was opened for, and the symbol.
    var onChooseSymbol: ((GroupID, String) -> Void)?

    /// Called with the group when a change of its icon starts, after the icon popover has opened beside its row. The
    /// list opens the popover itself, so this is a notice: the tab need not act on it.
    var onChangeIcon: ((GroupID) -> Void)?

    /// The table, so the tab can wire the Tab order.
    var tableView: NSTableView { table }

    /// The groups the list shows, in order.
    private var groups: [BarGroup] = []

    /// Whether a person may choose, drop, rename or command a group. False while the tab shows its lists read-only.
    private var listEnabled = true

    /// The controls the tab last gave the footer. Until it gives some, the footer shows nothing.
    private var groupControls: GroupControls?

    /// True while `show` moves the selection, so a mark the tab sets is not passed on as a choice.
    private var isUpdating = false

    /// The state the tab last gave, which waits while a name is being edited and goes on screen when the edit ends.
    private var deferredUpdate: ListState?

    /// What the tab shows in the list: the groups in order, the group marked, and whether the list may be edited.
    private struct ListState {
        let groups: [BarGroup]
        let selected: GroupID?
        let isEnabled: Bool
    }

    /// The header above the list.
    private let header = NSTextField(labelWithString: "Groups")
    /// The list itself: a scroll view with the table as its document view.
    private let scroll = NSScrollView()
    /// The row of group controls under the list: the add, remove and action controls.
    private let footer = FunctionsGroupFooter()
    /// The one column of the table: an icon and a name need no second one.
    private let column = NSTableColumn()
    /// The source list of the groups. It takes the drags that reorder the groups and the keys of the group commands.
    private let table = GroupListTableView()
    /// The in-place rename of a group's name in its row.
    private let nameEditor = GroupNameEditor()
    /// The icon popover, which reports the symbol chosen for the group it was opened for.
    private let symbolPopover = GroupSymbolPopover()

    /// Builds the column: the header, the list and the row of group controls under it, and the editing of a name.
    init() {
        super.init(frame: .zero)
        buildTable()
        buildColumn()
        wireFooter()
        wireTable()
        wireEditing()
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsGroupList is created in code only")
    }

    /// Shows `groups` in order and marks `selected`. The mark is programmatic, so `onSelect` is not called.
    /// `isEnabled` false dims the list and refuses a choice, a drop, a rename and a command, as the tab does while
    /// Edit Bar is active. The rows are reloaded only when the groups or that state change, so a redraw that brings
    /// nothing new cannot cancel a drag that is under way. While a name is being edited the rows stay as they are,
    /// and the new state goes on screen when the edit ends, so a refresh of the tab cannot cancel the edit.
    func update(groups: [BarGroup], selected: GroupID?, isEnabled: Bool) {
        deferredUpdate = ListState(groups: groups, selected: selected, isEnabled: isEnabled)
        nameEditor.refreshGroups(groups)
        if !isEnabled {
            nameEditor.cancel()
        }
        applyDeferredUpdate()
    }

    /// Gives the footer the controls of the tab: the add and remove states, the tooltips and the restore entries that
    /// `GroupControls` answers for the draft. Nil, which the tab gives while no draft is loaded, takes them all away,
    /// so the footer shows nothing rather than controls from a draft that is gone.
    func applyControls(_ controls: GroupControls?) {
        groupControls = controls
        refreshFooter()
    }

    /// The three controls of the group footer in the order Tab reaches them after the table: Add, Remove and the action
    /// menu. The tab puts them into the key view loop.
    var footerControls: [NSView] {
        footer.focusableControls
    }

    /// Moves keyboard focus into the list, so the Tab order of the tab can reach the rows with the keyboard alone.
    func focus() {
        _ = window?.makeFirstResponder(table)
    }

    /// Ends an open name edit before the tab saves, reverts or changes tab: a name the group may take is committed, and
    /// any other name goes back, so the list never shows a name the draft does not hold.
    func endNameEdit() {
        nameEditor.endForCommand()
    }

    /// Opens the name of the group `id` for editing in its row, as Return, a double-click and the Rename entry do.
    /// Nothing opens while the list is read-only or when the group is not in the list. The tab calls it for a group it
    /// has just added, so the new name can be typed at once.
    func beginRename(of id: GroupID) {
        guard listEnabled else { return }
        // An open edit ends first, as for any other command: a valid name is committed, and a refused
        // one goes back. The end may show a deferred state, so the row is looked up after it.
        nameEditor.endForCommand()
        guard let index = groups.firstIndex(where: { $0.id == id }), let row = rowView(at: index) else {
            return
        }
        nameEditor.begin(
            id: id, field: row.nameField, name: groups[index].name, groups: groups, focusAfter: table)
    }

    /// Sets up the table: a source list without a header, one column, 24 pt rows, one row chosen at a time, and a view
    /// drawn for every row. The table follows the size of the scroll view, so the bezel holds the whole width. A group
    /// row drags to reorder the groups, and a double-click on a row opens its name.
    private func buildTable() {
        table.headerView = nil
        table.style = .sourceList
        table.rowHeight = 24
        table.allowsMultipleSelection = false
        table.allowsEmptySelection = false
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(rowDoubleClicked(_:))
        table.addTableColumn(column)
        table.setAccessibilityLabel("Groups")
        table.autoresizingMask = [.width, .height]
        table.setDraggingSourceOperationMask(.move, forLocal: true)
        table.registerForDraggedTypes([Self.pasteboardType])
        scroll.documentView = table
        scroll.borderType = .bezelBorder
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(listScrolled(_:)), name: NSView.boundsDidChangeNotification,
            object: scroll.contentView)
    }

    /// Puts the header, the list and the row of group controls one under another and fixes the width of the column.
    /// The row keeps its height whatever it shows, so the controls cannot move the list.
    private func buildColumn() {
        header.font = Self.headerFont
        for sub in [header, scroll, footer] as [NSView] {
            sub.translatesAutoresizingMaskIntoConstraints = false
            addSubview(sub)
        }
        let naturalHeight = scroll.heightAnchor.constraint(equalToConstant: Self.naturalListHeight)
        naturalHeight.priority = .defaultLow
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.width),
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor, constant: Self.headerGap),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            footer.topAnchor.constraint(equalTo: scroll.bottomAnchor),
            footer.leadingAnchor.constraint(equalTo: leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: trailingAnchor),
            footer.heightAnchor.constraint(equalToConstant: Self.reservedFooterHeight),
            footer.bottomAnchor.constraint(equalTo: bottomAnchor),
            naturalHeight
        ])
    }

    /// Hands the presses of the footer on: Add and a Restore entry to the tab, each after an open name edit has ended,
    /// Remove and Rename to `runCommand`, and Change Icon to `changeIconOfSelected`.
    private func wireFooter() {
        footer.onAdd = { [weak self] in
            self?.nameEditor.endForCommand()
            self?.onAdd?()
        }
        footer.onRemove = { [weak self] in self?.runCommand(.remove) }
        footer.onRename = { [weak self] in self?.runCommand(.rename) }
        footer.onChangeIcon = { [weak self] in self?.changeIconOfSelected() }
        footer.onRestore = { [weak self] id in
            self?.nameEditor.endForCommand()
            self?.onRestore?(id)
        }
    }

    /// Hands the commands of the table's keys to `runCommand`, which answers them for the selected group.
    private func wireTable() {
        table.onKeyCommand = { [weak self] command in self?.runCommand(command) }
    }

    /// Hands the name editor's commit to the tab, its notes to the footer, and the end of an edit to the update that
    /// waited for it. The popover is wired when it is opened, since it serves one group at a time.
    private func wireEditing() {
        nameEditor.onCommit = { [weak self] id, name in self?.onRename?(id, name) }
        nameEditor.onNote = { [weak self] note in self?.footer.showNote(note) }
        nameEditor.onEnd = { [weak self] in self?.applyDeferredUpdate() }
    }

    /// Puts the deferred state on screen, unless a name is being edited, which keeps the rows until the edit ends.
    private func applyDeferredUpdate() {
        guard let state = deferredUpdate, !nameEditor.isEditing else { return }
        deferredUpdate = nil
        show(state)
    }

    /// Shows `state` in the table: reloads the rows when the groups or the read-only state change, marks the selected
    /// row and refreshes the footer.
    private func show(_ state: ListState) {
        isUpdating = true
        defer { isUpdating = false }
        let changed = state.groups != groups || state.isEnabled != listEnabled
        groups = state.groups
        listEnabled = state.isEnabled
        scroll.alphaValue = listEnabled ? 1 : Self.dimmedAlpha
        if changed {
            table.reloadData()
        }
        select(row(of: state.selected))
        refreshFooter()
    }

    /// The row of `selected`, or -1 when there is no selection or the group is not in the list.
    private func row(of selected: GroupID?) -> Int {
        guard let selected else { return -1 }
        return groups.firstIndex { $0.id == selected } ?? -1
    }

    /// Marks one row and nothing else. Called only from `show`, so nothing hears it as a choice.
    private func select(_ row: Int) {
        guard groups.indices.contains(row) else { return }
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
    }

    /// The id of the group the table selects, or nil when no row is selected.
    private var selectedGroupID: GroupID? {
        let row = table.selectedRow
        return groups.indices.contains(row) ? groups[row].id : nil
    }

    /// The id of the selected group when the reader may act on it: nil while the list is read-only or nothing is
    /// selected.
    private var actionableSelection: GroupID? {
        listEnabled ? selectedGroupID : nil
    }

    /// Passes a command on for the selected group, or opens its name for a rename. A removal passes only where
    /// `GroupControls` allows one, so the Delete key and the minus control agree. An open name edit ends first.
    private func runCommand(_ command: GroupListCommand) {
        guard let id = actionableSelection else { return }
        if command == .rename {
            beginRename(of: id)
            return
        }
        if command == .remove, groupControls?.canRemove != true { return }
        nameEditor.endForCommand()
        onCommand?(command, id)
    }

    /// Opens the icon popover of the selected group, beside its icon, from the action menu.
    private func changeIconOfSelected() {
        guard let id = actionableSelection else { return }
        changeIcon(of: id)
    }

    /// Starts a change of the icon of the group `id`: the icon popover opens beside the icon of its row, with the
    /// mark on its current icon, and `onChangeIcon` hears of it. An open name edit ends first, so the popover never
    /// opens beside a name that is still being typed. The popover reports a choice as `onChooseSymbol` for that group.
    private func changeIcon(of id: GroupID) {
        guard listEnabled else { return }
        nameEditor.endForCommand()
        guard let index = groups.firstIndex(where: { $0.id == id }), let row = rowView(at: index) else {
            return
        }
        symbolPopover.onChoose = { [weak self] symbol in
            guard let self, self.listEnabled else { return }
            self.onChooseSymbol?(id, symbol)
        }
        symbolPopover.show(
            current: groups[index].symbol, relativeTo: row.iconButton.bounds, of: row.iconButton)
        onChangeIcon?(id)
    }

    /// The row view of the group at `index`, scrolled into view and built when the table has not built it yet.
    private func rowView(at index: Int) -> FunctionsGroupRow? {
        table.scrollRowToVisible(index)
        return table.view(atColumn: 0, row: index, makeIfNecessary: true) as? FunctionsGroupRow
    }

    /// The icon button of a row was clicked: a change of that row's group's icon starts.
    @objc private func iconClicked(_ sender: NSButton) {
        let index = table.row(for: sender)
        guard groups.indices.contains(index) else { return }
        changeIcon(of: groups[index].id)
    }

    /// The list scrolled or was resized. A row that leaves the view takes its name field out of the window, which a
    /// refused edit could not leave cleanly, so an open name edit ends first, as it does for any command of the list.
    @objc private func listScrolled(_ notification: Notification) {
        nameEditor.endForCommand()
    }

    /// A double-click on a row opens the name of its group for editing.
    @objc private func rowDoubleClicked(_ sender: NSTableView) {
        let row = table.clickedRow
        guard groups.indices.contains(row) else { return }
        beginRename(of: groups[row].id)
    }

    /// Gives the footer its controls, and whether the selected group may be renamed or have its icon changed. The
    /// footer shows nothing until the tab has given it controls.
    private func refreshFooter() {
        footer.update(groupControls, canEditSelected: groupControls != nil && actionableSelection != nil)
    }

    /// The index in `groups` of the group the drag carries, read from the text on its pasteboard, or nil when the drag
    /// is not a group row of this list.
    private func sourceIndex(in pasteboard: NSPasteboard) -> Int? {
        guard let text = pasteboard.string(forType: Self.pasteboardType) else { return nil }
        return groups.firstIndex { $0.id.rawValue == text }
    }

    /// The drop of the group row the drag carries above `row`: the group and the index it ends up at, or nil when the
    /// drop is refused. It is refused while the list is read-only, while no move is wired, when the drag carries no
    /// group of this list, and when the drop leaves the groups as they stand. The drop line and the drop both read this
    /// one answer, so the two cannot disagree.
    private func groupDrop(_ info: NSDraggingInfo, above row: Int) -> (id: GroupID, place: Int)? {
        guard listEnabled, onMove != nil, let source = sourceIndex(in: info.draggingPasteboard),
            let place = GroupListDropRule.place(moving: source, droppedAbove: row, count: groups.count)
        else { return nil }
        return (id: groups[source].id, place: place)
    }

    /// Passes the choice of a person on to the tab. A mark set by `update` is skipped, and so is a list that is
    /// read-only, so the tab hears only taps and keys on a list it may edit.
    private func reportChoice() {
        guard !isUpdating, listEnabled, let onSelect = onSelect else { return }
        let row = table.selectedRow
        guard groups.indices.contains(row) else { return }
        onSelect(groups[row].id)
    }

    /// One row of the list, built for `group`: its icon in the slot, a click on which opens the icon popover, and its
    /// name, which a rename turns into a field in place.
    private func rowView(for group: BarGroup) -> FunctionsGroupRow {
        let icon = GroupSymbolImage.template(
            named: group.symbol, pointSize: FunctionsGroupRow.iconSide, description: group.name)
        let row = FunctionsGroupRow(
            group: group, icon: icon, target: self, iconAction: #selector(iconClicked(_:)))
        row.iconButton.isEnabled = listEnabled
        return row
    }
}

extension FunctionsGroupList: NSTableViewDataSource {
    /// One row per group, in the order the config keeps them.
    func numberOfRows(in tableView: NSTableView) -> Int {
        groups.count
    }

    /// The view of one row, or nil when the row is no longer there, which a table can ask for after a reload.
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard groups.indices.contains(row) else { return nil }
        return rowView(for: groups[row])
    }

    /// The drag a row starts: the id of its group on the pasteboard, or nothing while the list is read-only.
    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        guard listEnabled, groups.indices.contains(row) else { return nil }
        let writer = NSPasteboardItem()
        guard writer.setString(groups[row].id.rawValue, forType: Self.pasteboardType) else { return nil }
        return writer
    }

    /// Whether the group row the drag carries may be dropped above `row`. Only a list that is editable, with a move
    /// wired to it, and only a place that moves the group, takes the drop. The drop line is drawn only then.
    func tableView(
        _ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
        proposedDropOperation dropOperation: NSTableView.DropOperation
    ) -> NSDragOperation {
        guard groupDrop(info, above: row) != nil else { return [] }
        tableView.setDropRow(row, dropOperation: .above)
        return .move
    }

    /// Performs the drop: an open name edit ends first, then the group moves to the place the drop names, and `onMove`
    /// hears of it. A drop that is not a group row of this list, or that moves nothing, is refused.
    func tableView(
        _ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
        dropOperation: NSTableView.DropOperation
    ) -> Bool {
        nameEditor.endForCommand()
        guard let drop = groupDrop(info, above: row), let onMove else { return false }
        onMove(drop.id, drop.place)
        return true
    }
}

extension FunctionsGroupList: NSTableViewDelegate {
    /// Refuses every choice while the list is read-only, so neither a click nor a key moves the mark, and while a name
    /// is being edited, so the edit ends first, by its own name, Return or Escape, and the mark stays on its row.
    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        listEnabled && !nameEditor.isEditing
    }

    /// Passes on the group a person chose, which is the only way `onSelect` is called.
    func tableViewSelectionDidChange(_ notification: Notification) {
        reportChoice()
    }
}

/// The table of the group list. While it is the first responder it takes the keys of `GroupListKeyRule` and hands each
/// command to the list, so Return and Delete do not reach the default button of the window (Save) first. It takes those
/// keys even when the list is read-only, so they make no sound; the list decides what they do.
private final class GroupListTableView: NSTableView {
    /// Called with the command a key press asks for. The list answers it for the selected group.
    var onKeyCommand: ((GroupListCommand) -> Void)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // A key equivalent is handled only by the first responder, so that Return reaches the list before the default
        // button of the window takes the same key.
        guard window?.firstResponder === self, let command = Self.command(of: event) else {
            return super.performKeyEquivalent(with: event)
        }
        onKeyCommand?(command)
        return true
    }

    /// The command the key of `event` asks for, with only the Command and Option keys counted, as the rule reads them.
    private static func command(of event: NSEvent) -> GroupListCommand? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        return GroupListKeyRule.command(
            keyCode: event.keyCode, command: flags.contains(.command), option: flags.contains(.option))
    }
}
