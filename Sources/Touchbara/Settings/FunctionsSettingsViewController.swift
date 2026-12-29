import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The Settings > Functions tab: the items of the bar, group by group, in the Displayed list and the Hidden
/// list, with the buttons, the keys, the drops and the status line. The tab holds no rule
/// of its own: every enabled button, every drop and every key command is answered by the pure rules of Core
/// (`FunctionsActions`, `FunctionsKeyRule`, `FunctionsDropRule`), and every edit goes to the session's draft,
/// which tells this tab of the change so that it can redraw. Main thread only.
final class FunctionsSettingsViewController: NSViewController {
    /// The state of the tab and nothing but that: the draft the two lists read, the lock the tab and Edit Bar
    /// share, and the notice of a save that did not reach config.json.
    let session: FunctionsSessionController
    /// Opens the folder config.json lives in, which the status line offers while the file cannot be used.
    let openConfigFolder: () -> Void
    /// What the button sheet takes from the script side for a Run Script button.
    let scripts: ScriptSettingsHost
    /// Every view of the tab, built and laid out by `FunctionsTabControls`. The handlers in
    /// `FunctionsSettingsViewController+Actions` read them.
    let controls: FunctionsTabControls
    /// The list the user selected a row in last. Edit... acts on its selected row, and a sheet remembers it as its origin.
    var lastUsedList: FunctionsDropList = .displayed
    /// The button sheet while one is open. The tab closes it, unchanged, when the tab turns read-only.
    var buttonSheet: ButtonSheetController?
    /// The text of the Hidden list's search box, which filters that list. It is cleared when the shown group
    /// changes and when the tab is left.
    var hiddenQuery = ""

    /// Builds the tab over `session`, with `openConfigFolder` the one action the status line takes. Nothing
    /// is read here: the session loads the file when the tab comes on screen, so the tab starts empty.
    init(
        session: FunctionsSessionController, openConfigFolder: @escaping () -> Void,
        scripts: ScriptSettingsHost
    ) {
        self.scripts = scripts
        self.session = session
        self.openConfigFolder = openConfigFolder
        controls = FunctionsTabControls(
            pendingPicture: { [session] name in session.draft.pickedPicture(named: name) })
        super.init(nibName: nil, bundle: nil)
    }

    /// The tab is built in code only, so a nib could not build it.
    required init?(coder: NSCoder) {
        fatalError("FunctionsSettingsViewController is created in code only")
    }

    /// Takes the views `FunctionsTabControls` built as the view of the tab, and gives the window the size the
    /// tab wants: wide enough for its three columns, and tall enough for both lists to grow.
    override func loadView() {
        view = controls.view
        preferredContentSize = NSSize(width: FunctionsTabControls.width, height: FunctionsTabControls.height)
    }

    /// Binds the session and every control of the tab to `refresh`, the one place that redraws the tab: a
    /// change of the draft, of the lock or of a save reaches it through the session, and every control
    /// reports through the same way.
    override func viewDidLoad() {
        super.viewDidLoad()
        bind()
    }

    /// The tab comes on screen: the session takes the file for the tab and loads it, and the tab draws what
    /// it holds afterwards, since the load may have brought another group, a problem with the file, or no
    /// session.
    override func viewWillAppear() {
        super.viewWillAppear()
        session.tabShown()
        refresh()
    }

    /// The tab goes off screen, to another tab or with the window: an open name edit ends first, so the name is
    /// either in the draft or put back before the tab lets go of the file.
    override func viewWillDisappear() {
        super.viewWillDisappear()
        controls.groupList.endNameEdit()
    }

    /// The tab goes off screen: the session lets the file go and, once the draft is clean, the draft with it,
    /// so that Edit Bar can take the file next.
    override func viewDidDisappear() {
        super.viewDidDisappear()
        resetHiddenSearch()
        session.tabHidden()
    }

    /// The tab is on screen in a window, so the controls are put in the order the Tab key follows from here
    /// on. That happens now and not at load time, since a key view loop needs the views of a window.
    override func viewDidAppear() {
        super.viewDidAppear()
        setTabOrder()
    }

    /// Redraws everything the tab shows from the session: the groups, the two lists, every button, the row of
    /// the selected item and the status line. It reads the session and writes to the views only, so it is
    /// safe at any time and cheap enough to run after every change. With no draft loaded every button is off,
    /// both lists are empty and no message stands.
    func refresh() {
        refreshLists(model: session.draft.listModel)
        refreshSelectionState()
        closeSheetIfReadOnly()
    }

    /// Only what a new selection changes: the flags of the pure rule read with the rows the two lists hold
    /// selected, the seven buttons, the row of the selected item with its Width control, and the status line. It
    /// never touches the lists and never reloads the groups column, so a selection made in a list cannot interrupt
    /// a drag that is under way on that same list.
    func refreshSelectionState() {
        let actions = currentActions(model: session.draft.listModel)
        refreshButtons(actions: actions)
        controls.selectedItemRow.update(isVisible: actions?.showsSelectedItemRow == true)
        refreshWidthControls()
        refreshStatus()
        refreshBuilderButtons()
    }

    /// The groups column and the two lists: the groups of the config with the shown one marked, and the rows
    /// of the model in both lists. All three are unusable while the tab is read-only, which is Edit Bar
    /// holding the file or the config file being unusable. The group footer and Reset Group take the same
    /// read-only answer, from `GroupControls`, so the footer's controls and the list never disagree.
    private func refreshLists(model: FunctionsListModel?) {
        let readOnly = session.isReadOnly
        let groups = session.draft.session?.resultingConfig.groups ?? []
        let groupControls = currentGroupControls()
        controls.groupList.applyControls(groupControls)
        refreshGroupButtons(groupControls)
        controls.groupList.update(groups: groups, selected: session.draft.shownGroup, isEnabled: !readOnly)
        controls.displayed.update(
            rows: FunctionsPaneRow.displayed(model?.displayed ?? []), isEnabled: !readOnly)
        refreshHidden(isEnabled: !readOnly)
    }

    /// The seven buttons of the tab, in the order the Tab key follows them, so the redraw and the key loop
    /// name them in one list.
    private func tabButtons() -> [NSButton] {
        [
            controls.hideButton, controls.upButton, controls.downButton, controls.resetButton,
            controls.showButton, controls.revertButton, controls.saveButton
        ]
    }

    /// The seven buttons of the tab, set from the flags of the pure rule: all of them off while no draft is
    /// loaded, since then there is no row to act on and nothing to save. Reset Group is the one exception: its
    /// state comes from the group controls in `refreshGroupButtons`, which every refresh sets as well.
    private func refreshButtons(actions: FunctionsActions?) {
        guard let actions else {
            for button in tabButtons() {
                button.isEnabled = false
            }
            return
        }
        controls.hideButton.isEnabled = actions.canHide
        controls.upButton.isEnabled = actions.canMoveUp
        controls.downButton.isEnabled = actions.canMoveDown
        controls.showButton.isEnabled = actions.canShow
        controls.revertButton.isEnabled = actions.canRevert
        controls.saveButton.isEnabled = actions.canSave
    }

    /// The status line: the problem of the config file, then the line that
    /// says Edit Bar holds the file, then the message of the draft, and nothing at all. The one button of the
    /// line belongs to the state that shows, so it is set with the text and hidden with it.
    private func refreshStatus() {
        if let problem = session.problem {
            controls.setStatus(text: "Config: " + problem, color: .systemRed, showsIcon: true)
            controls.setActionButton(
                title: "Open Config Folder", target: self,
                action: #selector(FunctionsSettingsViewController.openConfigFolderPressed))
            return
        }
        if let line = session.readOnlyLine {
            controls.setStatus(text: line, color: .secondaryLabelColor, showsIcon: false)
            controls.setActionButton(
                title: SessionLock.doneEditingTitle, target: self,
                action: #selector(FunctionsSettingsViewController.doneEditingPressed))
            return
        }
        if let message = session.draft.message {
            controls.setStatus(
                text: message, color: session.lastSaveFailed ? .systemRed : .secondaryLabelColor,
                showsIcon: true)
            controls.setActionButton(title: "", target: nil, action: nil)
            return
        }
        // The lowest priority: the line that the shown group holds no item stands only when nothing else does.
        if let note = currentGroupControls()?.emptyGroupNote {
            controls.setStatus(text: note, color: .secondaryLabelColor, showsIcon: false)
            controls.setActionButton(title: "", target: nil, action: nil)
            return
        }
        controls.setStatus(text: "", color: .labelColor, showsIcon: false)
        controls.setActionButton(title: "", target: nil, action: nil)
    }

    /// Binds the session and every control of the tab, and gives the buttons their handlers. The groups
    /// column switches the group through the draft, both lists report the selection, the keys, the drops and
    /// the menu of their rows, and a double click on a Hidden row places the entry it holds. The groups column
    /// reports its commands to the handlers of its own extension, and a save or a revert first ends an open name
    /// edit, so the name is part of what the save answers.
    private func bind() {
        session.onChange = { [weak self] in
            self?.refresh()
        }
        session.willSettle = { [weak self] in
            self?.controls.groupList.endNameEdit()
        }
        controls.groupList.onSelect = { [weak self] group in
            self?.resetHiddenSearch()
            self?.session.draft.showGroup(group)
        }
        bindGroupList()
        bind(controls.displayed, list: .displayed)
        bind(controls.hidden, list: .hidden)
        controls.hidden.onActivate = { [weak self] row in
            self?.showHiddenRow(at: row)
        }
        controls.displayed.onActivate = { [weak self] row in
            self?.editRow(in: .displayed, at: row)
        }
        wireButtons()
        wireWidthControls()
        wireHiddenSearch()
    }

    /// The closures of one list: the selection only recomputes what the selection changes, so that a click
    /// in a list never reloads that list and cancels a drag under way, the keys and the drops go to the
    /// handlers of the tab, which ask the rules of Core, and the rows carry the menu of their own list.
    private func bind(_ pane: FunctionsListPane, list: FunctionsDropList) {
        pane.onSelectionChange = { [weak self] _ in
            self?.lastUsedList = list
            self?.refreshSelectionState()
        }
        pane.onKeyCommand = { [weak self] command in
            self?.run(command)
        }
        pane.canDrop = { [weak self] payload, row in
            self?.allowsDrop(payload, on: list, at: row) ?? false
        }
        pane.onDrop = { [weak self] payload, row in
            self?.performDrop(payload, on: list, at: row) ?? false
        }
        pane.contextItems = { [weak self] row in
            self?.menuItems(in: list, at: row) ?? []
        }
    }

    /// Gives every button of the tab its handler, since the controls build them without a target of their
    /// own: the handlers of the tab live in its Actions extension, which is the same type in another file.
    private func wireButtons() {
        let wired: [(NSButton, Selector)] = [
            (controls.hideButton, #selector(FunctionsSettingsViewController.hidePressed)),
            (controls.upButton, #selector(FunctionsSettingsViewController.moveUpPressed)),
            (controls.downButton, #selector(FunctionsSettingsViewController.moveDownPressed)),
            (controls.resetButton, #selector(FunctionsSettingsViewController.resetPressed)),
            (controls.showButton, #selector(FunctionsSettingsViewController.showPressed)),
            (controls.newButton, #selector(FunctionsSettingsViewController.newButtonPressed)),
            (controls.editButton, #selector(FunctionsSettingsViewController.editButtonPressed)),
            (controls.revertButton, #selector(FunctionsSettingsViewController.revertPressed)),
            (controls.saveButton, #selector(FunctionsSettingsViewController.savePressed))
        ]
        for (button, action) in wired {
            button.target = self
            button.action = action
        }
    }

    /// The controls in the order the Tab key follows them: the groups, the three group controls under them, the
    /// Displayed list, the four buttons of that list, the Hidden list, Show, the Width stepper and Auto of the
    /// selected item, and the two buttons at the bottom. The last of them leads back to the groups, so the loop
    /// closes. The order is the reading order of the tab, top to bottom and left to right.
    func setTabOrder() {
        let groups: [NSView] = [controls.groupList.tableView]
        let groupControls = controls.groupList.footerControls
        let widths = controls.selectedItemRow.widthControls
        let rest: [NSView] = [
            controls.displayed.tableView, controls.hideButton,
            controls.upButton, controls.downButton, controls.resetButton, controls.search,
            controls.hidden.tableView,
            controls.showButton, controls.newButton, controls.editButton, widths.stepper, widths.autoButton,
            controls.revertButton, controls.saveButton
        ]
        let order = groups + groupControls + rest
        for (index, control) in order.enumerated() {
            control.nextKeyView = order[(index + 1) % order.count]
        }
    }

    /// The flags every control of the tab follows right now: the pure rule of Core read from `model` and from
    /// the rows the two lists hold selected. Nil while no draft is loaded, which enables no button at all.
    func currentActions(model: FunctionsListModel?) -> FunctionsActions? {
        currentActions(
            model: model, displayedSelection: controls.displayed.selectedIndex,
            hiddenEntry: selectedHiddenEntry)
    }

    /// The flags of the tab for one row of a right-click menu: the same rule, read with `displayedSelection`
    /// and `hiddenEntry` the rows the menu is built for, so an entry of one list is never enabled by the
    /// selection of the other. An entry of the inventory is read by its inventory index, and an installed app by
    /// the flag the rule takes for it, and an app button of an app's block by its own flag. Nil while no draft
    /// is loaded.
    func currentActions(
        model: FunctionsListModel?, displayedSelection: Int?, hiddenEntry: HiddenRow?
    ) -> FunctionsActions? {
        guard let model else { return nil }
        return FunctionsActions(
            model: model, displayedSelection: displayedSelection,
            hiddenSelection: hiddenEntry.flatMap(Self.inventoryIndex(of:)),
            isDirty: session.hasUnsavedChanges, isReadOnly: session.isReadOnly,
            installedSelected: hiddenEntry.map(Self.isInstalled) ?? false,
            appCommandSelected: hiddenEntry.map(Self.isAppCommand) ?? false)
    }

    /// The id of the item the Displayed list holds selected: the id of that row when it is not the pinned
    /// group switch row, and nil when no row is selected, when the row reaches past the model, or when it is
    /// that switch, which stands for no item of the bar.
    func selectedDisplayedID() -> String? {
        guard let model = session.draft.listModel, let index = controls.displayed.selectedIndex,
            model.displayed.indices.contains(index)
        else { return nil }
        let row = model.displayed[index]
        return row.isPinned ? nil : row.id
    }
}
