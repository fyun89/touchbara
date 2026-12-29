import AppKit
import CoreGraphics
import TouchbaraCore

/// One context-menu entry of a row. The tab that owns the two lists builds the entries of a row, so the pane
/// holds no menu of its own.
struct FunctionsContextItem {
    /// The words the entry shows.
    let title: String
    /// False draws the entry greyed out, and a greyed entry does nothing when it is picked.
    let isEnabled: Bool
    /// What the entry does when the reader picks it.
    let handler: () -> Void
    /// True for the line that separates two groups of entries. It has no words, no handler and no action.
    var isSeparator = false

    /// The line that separates the entries of a row menu.
    static var separator: FunctionsContextItem {
        FunctionsContextItem(title: "", isEnabled: false, handler: {}, isSeparator: true)
    }
}

/// The target of the entries of one open context menu: a menu item sends its action here, and the target runs
/// the handler of the entry the item stands for. One menu is open at a time, so the target holds the entries
/// of the menu that is open now, and every item carries its own place among them as its tag. The pane keeps
/// the target alive, so a menu that is still open cannot lose its target.
final class FunctionsContextTarget: NSObject {
    /// The entries of the menu that is open now, in menu order.
    private var entries: [FunctionsContextItem] = []

    /// Sets the entries of the menu that is being built, before its items are added, so the tag of an item
    /// names its own entry.
    func setEntries(_ entries: [FunctionsContextItem]) {
        self.entries = entries
    }

    /// Runs the handler of the entry `sender` stands for, by its tag, and nothing at all when the tag is no
    /// longer one of the entries: a menu built for a row that is gone by the time it is picked runs no
    /// handler.
    @objc func run(_ sender: NSMenuItem) {
        guard entries.indices.contains(sender.tag) else { return }
        entries[sender.tag].handler()
    }
}

/// The table of one Functions list. It reads the key events itself, since which key asks for which command
/// depends on the list it shows, and it opens the right-click menu of the row a click lands on. Everything
/// else it leaves to the pane that is its data source and its delegate.
final class FunctionsTableView: NSTableView {
    /// The list this table shows, which the key rule reads to name the command of a key press.
    let list: FunctionsDropList
    /// The command a key press asks for, or nil when no key of the rule is down. The pane sets it, so the
    /// rule of a key stays in Core and the table holds none.
    var onKeyCommand: ((FunctionsKeyCommand) -> Void)?
    /// Builds the right-click menu of a row, or nil when the row has no menu. The pane sets it.
    var rowMenu: ((Int) -> NSMenu?)?

    init(list: FunctionsDropList) {
        self.list = list
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsTableView is created in code only")
    }

    override func keyDown(with event: NSEvent) {
        guard let command = command(of: event) else {
            super.keyDown(with: event)
            return
        }
        onKeyCommand?(command)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // A key equivalent is handled only by the first responder of the window, so that Return in the Hidden
        // list places the selected row before the default button of the window takes the same key.
        guard window?.firstResponder === self else { return super.performKeyEquivalent(with: event) }
        guard let command = command(of: event) else { return super.performKeyEquivalent(with: event) }
        onKeyCommand?(command)
        return true
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let row = row(at: convert(event.locationInWindow, from: nil))
        guard row >= 0, let rowMenu else { return nil }
        // The menu acts on the row the click landed on, so that row is selected before the menu is built, unless
        // the delegate refuses the row, as it does for a heading.
        if delegate?.tableView?(self, shouldSelectRow: row) != false {
            selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        }
        return rowMenu(row)
    }

    /// The command `event` asks for in `list`, or nil when the rule names none: only the two modifiers the
    /// rule reads are counted, so every other modifier a press carries is left out of the question.
    private func command(of event: NSEvent) -> FunctionsKeyCommand? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        return FunctionsKeyRule.command(
            keyCode: event.keyCode, command: flags.contains(.command),
            option: flags.contains(.option), in: list)
    }
}

/// One of the two lists of the Functions tab: the Displayed list of the shown group in bar order, or the
/// Hidden list of what the popup offers for it. It shows the rows the tab gives it and turns what happens on
/// it into values of Core, so no decision about a drop or a key lives here. Main thread only.
final class FunctionsListPane: NSView {
    /// The pasteboard type a Functions row drag writes and reads. It names the app, so a drag of another view
    /// is never read as a row of one of these lists.
    static let pasteboardType = NSPasteboard.PasteboardType("com.touchbara.functions-row")
    /// The opacity a disabled list is drawn at: it is still readable, and it takes nothing.
    private static let dimmedAlpha: CGFloat = 0.5
    /// The gap in points between the header and the list below it.
    private static let headerGap: CGFloat = 6
    /// The point size of the header, which is the weight of a section head rather than of a row.
    private static let headerSize: CGFloat = 13
    /// The width in points of a header accessory, such as the search box of the Hidden list.
    private static let accessoryWidth: CGFloat = 200

    private let list: FunctionsDropList
    private let table: FunctionsTableView
    private let scroll = NSScrollView()
    private let headerLabel = NSTextField(labelWithString: "")
    private let contextTarget = FunctionsContextTarget()
    /// The pictures the draft holds before Save, by file name, which the rows draw ahead of the saved ones.
    private let pendingPicture: (String) -> CGImage?
    /// The rows now shown, in the order the list draws them: the item rows, and for the Hidden list its headings and
    /// messages.
    private(set) var rows: [FunctionsPaneRow] = []
    /// False while the tab holds the list unusable: the rows are then drawn dimmed, no row can be picked in
    /// it, and nothing can be dragged out of it or dropped on it.
    private var isInteractive = true
    /// True while the pane changes the table itself, so a change it makes is never reported as one the user
    /// made.
    private var isUpdating = false

    /// A selection the user made in the list, and nil when the user cleared it. A selection the pane made is
    /// not reported here.
    var onSelectionChange: ((Int?) -> Void)?
    /// A double click on a row.
    var onActivate: ((Int) -> Void)?
    /// A key press that `FunctionsKeyRule` maps to a command.
    var onKeyCommand: ((FunctionsKeyCommand) -> Void)?
    /// Whether a drop of `payload` above `row` is allowed.
    var canDrop: ((FunctionsDragPayload, Int) -> Bool)?
    /// Performs the drop and answers true when it was applied.
    var onDrop: ((FunctionsDragPayload, Int) -> Bool)?
    /// The right-click menu of a row, or nil for none.
    var contextItems: ((Int) -> [FunctionsContextItem])?

    /// A pane of `list`, titled `title` and named `accessibilityName` for accessibility. Its rows draw their pictures
    /// through `pendingPicture`, so the list shows what the draft holds before Save. `headerAccessory`, when given,
    /// sits at the right end of the header row, as the search box of the Hidden list does.
    init(
        list: FunctionsDropList, title: String, accessibilityName: String,
        pendingPicture: @escaping (String) -> CGImage?, headerAccessory: NSView? = nil
    ) {
        self.list = list
        self.pendingPicture = pendingPicture
        table = FunctionsTableView(list: list)
        super.init(frame: .zero)
        headerLabel.stringValue = title
        headerLabel.font = NSFont.boldSystemFont(ofSize: FunctionsListPane.headerSize)
        table.setAccessibilityLabel(accessibilityName)
        buildTable()
        buildScroll()
        buildLayout(accessory: headerAccessory)
        table.setDraggingSourceOperationMask(.move, forLocal: true)
        table.registerForDraggedTypes([FunctionsListPane.pasteboardType])
        wireTable()
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsListPane is created in code only")
    }

    /// The table, so the tab can put it in the order the Tab key follows.
    var tableView: NSTableView { table }

    /// The selected row index, or nil when no row is selected. Setting it selects or clears a row without
    /// saying anything about it, since only a selection the user makes is news for the tab.
    var selectedIndex: Int? {
        get { table.selectedRow >= 0 ? table.selectedRow : nil }
        set { select(newValue) }
    }

    /// The id of the selected row, or nil when no row is selected or the selected row is a heading or a message.
    var selectedRowID: String? {
        rowID(atRow: table.selectedRow)
    }

    /// The id of the row at `row`, or nil for a heading, a message or a row past the end of the list.
    func rowID(atRow row: Int) -> String? {
        guard rows.indices.contains(row) else { return nil }
        return rows[row].rowID
    }

    /// The item rows of the list in draw order, which the builder's selection rules read.
    var entryRows: [FunctionsRow] {
        rows.compactMap(\.functionsRow)
    }

    /// Selects the row with `id`, or clears the selection when no row of the list has that id.
    func selectRow(id: String) {
        select(rows.firstIndex { $0.rowID == id })
    }

    /// Selects the first item or entry row of the list, or clears the selection when the list has none.
    func selectFirstEntry() {
        select(rows.firstIndex { $0.rowID != nil })
    }

    /// Shows `rows` and sets whether the list takes anything. The selection stays on the row with the same id
    /// when the new rows still hold it, in both lists, and clears otherwise. A list that is not interactive is
    /// drawn dimmed, and no row of it can be picked by the reader. A call that brings nothing new, the same rows
    /// and the same interactivity as the list shows now, returns at once and reloads no table, so a redraw with
    /// nothing changed cannot cancel a drag or move the selection under the reader's pointer.
    func update(rows: [FunctionsPaneRow], isEnabled: Bool) {
        guard rows != self.rows || isEnabled != isInteractive else { return }
        // The id is read from the rows now shown, before the new ones are stored, since it is the one thing
        // that names the selected row: the new rows are then searched by that id and not by the old place.
        let selectedID = rowID(atRow: table.selectedRow)
        isUpdating = true
        defer { isUpdating = false }
        self.rows = rows
        let kept = keptSelection(id: selectedID, in: rows)
        isInteractive = isEnabled
        alphaValue = isEnabled ? 1 : FunctionsListPane.dimmedAlpha
        table.reloadData()
        select(kept)
        fitTable()
    }

    /// Moves the keyboard focus into the list, so that the keys of the list reach the table and not the
    /// buttons of the tab around it.
    func focus() {
        window?.makeFirstResponder(table)
    }

    /// The table itself: one column, no header, a row of 24 points, one row at a time, and no grid lines. The
    /// pane is the data source, the delegate and the target of the table, so the rows, the drop and the
    /// double click all reach it.
    private func buildTable() {
        table.headerView = nil
        table.style = .plain
        table.rowHeight = FunctionsRowCell.rowHeight
        table.gridStyleMask = []
        table.floatsGroupRows = true
        table.allowsMultipleSelection = false
        table.allowsEmptySelection = true
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(doubleClicked)
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("row"))
        column.title = ""
        table.addTableColumn(column)
    }

    /// The scroll view around the table, with the hairline border of a list and a scroller for a list longer
    /// than the room it has.
    private func buildScroll() {
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.borderType = .bezelBorder
    }

    /// The header above the scroll view and the scroll view below it, both filling the pane's width. A header
    /// accessory, when there is one, sits at the right end of the header row, after the title.
    private func buildLayout(accessory: NSView?) {
        headerLabel.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(headerLabel)
        addSubview(scroll)
        var constraints = [
            headerLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            headerLabel.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(
                equalTo: headerLabel.bottomAnchor, constant: FunctionsListPane.headerGap),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]
        if let accessory {
            constraints += buildAccessory(accessory)
        }
        NSLayoutConstraint.activate(constraints)
    }

    /// The constraints of the header accessory: its width, its right edge at the pane's right edge, and its centre on
    /// the line of the title, with the room after the title kept.
    private func buildAccessory(_ accessory: NSView) -> [NSLayoutConstraint] {
        accessory.translatesAutoresizingMaskIntoConstraints = false
        addSubview(accessory)
        let width = accessory.widthAnchor.constraint(equalToConstant: FunctionsListPane.accessoryWidth)
        width.priority = .defaultHigh
        return [
            width,
            accessory.trailingAnchor.constraint(equalTo: trailingAnchor),
            accessory.centerYAnchor.constraint(equalTo: headerLabel.centerYAnchor),
            accessory.leadingAnchor.constraint(
                greaterThanOrEqualTo: headerLabel.trailingAnchor, constant: FunctionsListPane.headerGap)
        ]
    }

    /// Hands the table the closures of the pane, so a key press and a right click reach the pane, which owns
    /// what they do.
    private func wireTable() {
        table.onKeyCommand = { [weak self] command in
            self?.onKeyCommand?(command)
        }
        table.rowMenu = { [weak self] row in
            self?.menu(forRow: row)
        }
    }

    /// The row the selection stays on when the rows change, or nil when the new rows hold no row with the id the
    /// selected row had, since a selection that names a row that is gone would name nothing. Both lists keep the
    /// selection by id: an item that moved in Displayed stays selected at its new place, and an entry of Hidden
    /// stays selected when a search or a scan result moves the rows around it.
    private func keptSelection(id: String?, in newRows: [FunctionsPaneRow]) -> Int? {
        guard let kept = HiddenSelection.keptEntry(id, in: newRows) else { return nil }
        return newRows.firstIndex { $0.rowID == kept }
    }

    /// Selects `index`, or clears the selection when it is nil or when no row of the list stands for it. The
    /// flag is up while the table changes, so a selection the pane makes is never reported as one the user
    /// made.
    private func select(_ index: Int?) {
        isUpdating = true
        defer { isUpdating = false }
        guard let index, rows.indices.contains(index), rows[index].rowID != nil else {
            table.selectRowIndexes(IndexSet(), byExtendingSelection: false)
            return
        }
        table.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
    }

    /// The rows are sized again whenever the pane is laid out, which is what happens when the tab sizes the
    /// pane with constraints and when its height changes with the rows.
    override func layout() {
        super.layout()
        fitTable()
    }

    /// The rows are sized again whenever the pane is given a new size, which is what happens when a tab sizes
    /// its views with frames instead of with constraints.
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        fitTable()
    }

    /// Sizes the table to what the scroll view shows, or to its rows when they are taller, so that no row is
    /// cut off and a long list scrolls. The single column takes the width of the table, so the rows fill the
    /// pane. A pane that is not on screen yet has nothing to size to, so it keeps the size it has.
    private func fitTable() {
        let visible = scroll.contentView.bounds.size
        guard visible.width > 0 else { return }
        let size = NSSize(width: visible.width, height: max(visible.height, documentHeight))
        guard table.frame.size != size else { return }
        table.frame = NSRect(origin: table.frame.origin, size: size)
        table.tableColumns.first?.width = size.width
    }

    /// The height in points the rows take: the height of every row, plus the gaps the table leaves between
    /// two of them.
    private var documentHeight: CGFloat {
        let gaps = CGFloat(max(rows.count - 1, 0)) * table.intercellSpacing.height
        return CGFloat(rows.count) * table.rowHeight + gaps
    }

    /// The payload a drag of `row` carries: the id of the item for a Displayed row, the index of the entry for a
    /// Hidden entry, and the id of an installed app for an installed row. A pinned row drags nothing, since the group
    /// switch row stands for no item, and so does a heading or a message. A list that is not interactive drags
    /// nothing either.
    private func payload(ofRow row: Int) -> FunctionsDragPayload? {
        guard isInteractive, rows.indices.contains(row) else { return nil }
        return rows[row].dragPayload
    }

    /// The payload a drag carries, or nil when its text is not one of the two payload forms, so that a drag
    /// from anywhere else in the app drops nothing here instead of guessing a row.
    private static func payload(in pasteboard: NSPasteboard) -> FunctionsDragPayload? {
        guard let text = pasteboard.string(forType: FunctionsListPane.pasteboardType) else { return nil }
        return FunctionsDragPayload(text: text)
    }

    /// The row a drop reports to the tab: the row of the table in Displayed, and 0 in Hidden, which is one
    /// whole target and has no order of its own to place an entry in.
    private func reportedRow(_ row: Int) -> Int {
        list == .hidden ? 0 : row
    }

    /// Where a drop is placed while the drag is over the table. The Displayed list is ordered, so a drop
    /// always lands at a place in it: the proposed row above it, which is what an "on" proposal becomes too,
    /// since a drop on a row and a drop above it ask for the same place. The Hidden list has no order to
    /// place an entry in, so the whole list is the target.
    private func setProposal(row: Int, on tableView: NSTableView) {
        switch list {
        case .displayed:
            tableView.setDropRow(row, dropOperation: .above)
        case .hidden:
            tableView.setDropRow(-1, dropOperation: .on)
        }
    }

    /// The right-click menu of `row`: its entries, greyed out while the list is not interactive, and every
    /// entry runs its handler through `contextTarget`, which this pane keeps alive for the menu that is open.
    /// Nil when the pane holds no entries for the row, which leaves the right click without a menu.
    private func menu(forRow row: Int) -> NSMenu? {
        guard let contextItems else { return nil }
        let items = contextItems(row)
        guard !items.isEmpty else { return nil }
        contextTarget.setEntries(items)
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (index, item) in items.enumerated() {
            guard !item.isSeparator else {
                menu.addItem(.separator())
                continue
            }
            menu.addItem(makeEntry(title: item.title, tag: index, isEnabled: item.isEnabled && isInteractive))
        }
        return menu
    }

    /// One entry of a row menu: its words, its own place among the entries of the menu as its tag, and its
    /// action to the target this pane keeps alive. The menu draws what is said here, since it enables no item
    /// by itself.
    private func makeEntry(title: String, tag: Int, isEnabled: Bool) -> NSMenuItem {
        let entry = NSMenuItem(
            title: title, action: #selector(FunctionsContextTarget.run(_:)), keyEquivalent: "")
        entry.target = contextTarget
        entry.tag = tag
        entry.isEnabled = isEnabled
        return entry
    }

    /// A double click runs the own action of the row it landed on. The table reports the row it was clicked
    /// on, and a click on no row asks for nothing.
    @objc private func doubleClicked() {
        let row = table.clickedRow
        guard row >= 0, rowID(atRow: row) != nil else { return }
        onActivate?(row)
    }
}

extension FunctionsListPane: NSTableViewDataSource {
    /// One row per row of the list the pane shows.
    func numberOfRows(in tableView: NSTableView) -> Int {
        rows.count
    }

    /// The cell of `row`, reused by its identifier or built new, and set to what the row says: an item row draws as
    /// the item cell does, and a heading or a message draws as a text cell.
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard rows.indices.contains(row) else { return nil }
        switch rows[row] {
        case .row(let shown, _):
            let reused = tableView.makeView(withIdentifier: FunctionsRowCell.reuseID, owner: nil)
            let cell =
                (reused as? FunctionsRowCell)
                ?? FunctionsRowCell(frame: .zero, pendingPicture: pendingPicture)
            cell.identifier = FunctionsRowCell.reuseID
            cell.configure(with: shown)
            return cell
        case .heading(let section):
            let cell = textCell(in: tableView)
            cell.configure(heading: section)
            return cell
        case .appHeading(let text):
            let cell = textCell(in: tableView)
            cell.configure(appHeading: text)
            return cell
        case .message(let message):
            let cell = textCell(in: tableView)
            cell.configure(message: message)
            return cell
        }
    }

    /// A text cell reused by its identifier or built new, for a heading or a message.
    private func textCell(in tableView: NSTableView) -> FunctionsTextCell {
        let reused = tableView.makeView(withIdentifier: FunctionsTextCell.reuseID, owner: nil)
        let cell = (reused as? FunctionsTextCell) ?? FunctionsTextCell()
        cell.identifier = FunctionsTextCell.reuseID
        return cell
    }

    /// The drag a row starts: its payload as text on the pasteboard, or nothing at all for a pinned row and
    /// while the list is not interactive, which is what makes those rows no drag.
    func tableView(
        _ tableView: NSTableView, pasteboardWriterForRow row: Int
    ) -> NSPasteboardWriting? {
        guard let payload = payload(ofRow: row) else { return nil }
        let writer = NSPasteboardItem()
        guard writer.setString(payload.text, forType: FunctionsListPane.pasteboardType) else { return nil }
        return writer
    }
}

extension FunctionsListPane: NSTableViewDelegate {
    /// A row is picked only while the list is interactive, so a disabled list takes no selection from the reader,
    /// and only when it is an item or an entry, so a heading or a message never takes a selection.
    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        isInteractive && rowID(atRow: row) != nil
    }

    /// A heading of the Hidden list, and the heading of an app's buttons, is drawn as a group row, which stays in place
    /// while the list scrolls.
    func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool {
        guard rows.indices.contains(row) else { return false }
        switch rows[row] {
        case .heading, .appHeading:
            return true
        case .row, .message:
            return false
        }
    }

    /// The selection the user made, and nothing else: a selection the pane made while it updated the rows or
    /// while the tab set `selectedIndex` is not news.
    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !isUpdating else { return }
        onSelectionChange?(table.selectedRow >= 0 ? table.selectedRow : nil)
    }

    /// Whether a drop of the payload the drag carries is allowed on `row`. Nothing is allowed while the list
    /// is not interactive, for a drag whose text is no payload, or when the tab says no; an allowed drop
    /// moves.
    func tableView(
        _ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
        proposedDropOperation dropOperation: NSTableView.DropOperation
    ) -> NSDragOperation {
        guard isInteractive, let payload = Self.payload(in: info.draggingPasteboard) else { return [] }
        guard canDrop?(payload, reportedRow(row)) ?? false else { return [] }
        setProposal(row: row, on: tableView)
        return .move
    }

    /// Performs the drop the drag carries and answers whether the tab applied it. A drop of a drag that is no
    /// longer understood, and a drop the tab did not perform, change nothing.
    func tableView(
        _ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
        dropOperation: NSTableView.DropOperation
    ) -> Bool {
        guard isInteractive, let payload = Self.payload(in: info.draggingPasteboard) else { return false }
        return onDrop?(payload, reportedRow(row)) ?? false
    }
}
