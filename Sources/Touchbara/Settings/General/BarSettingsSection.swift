import AppKit
import TouchbaraCore

/// What the Bar block of the General tab takes from the app: the Default Group, the Secondary Group, the apps with their
/// own choice and the return settings the bar runs with, read from the running config, and the ways to set them. The
/// coordinator implements it, so the tab never touches the config owner.
protocol BarSettingsHost: AnyObject {
    /// The seconds the running config holds for a temporary view to wait. "Never" keeps them, since the file keeps them
    /// while the timer is off, so a choice of "never" writes these back.
    var returnSeconds: Int { get }
    /// What the block shows, read from the running config. `keptChoice` is the click choice to show while the timer is
    /// "never", which the file does not hold then.
    func barSettings(keptChoice: ReturnClickChoice) -> BarSettingsModel
    /// The apps with their own choice, read from the running config, with the names and icons of the apps installed.
    func appChoices() -> AppChoicesModel
    /// Chooses the Default Group: App Group, or one group of the bar. The config owner writes it, and the bar takes it at
    /// once.
    func chooseDefaultGroup(_ choice: DefaultGroupChoice)
    /// Sets the Secondary Group, which is the main view of the whole bar while App Group is the Default Group.
    func setMainView(_ id: GroupID)
    /// Saves the held changes of the apps list in one write, and says what came of it. A refused save keeps the changes
    /// held in the list, so the list shows why and saves again.
    func saveAppChoices(_ changes: [AppChoiceChange]) -> ConfigUpdateOutcome
    /// Sets the return settings, the seconds and the clicks of `policy`, and the bar takes them at once.
    func setReturn(_ policy: ReturnPolicy)
    /// Sets what holding fn shows: one group of the bar, or the next group. The bar takes it at once.
    func setFnHold(_ choice: FnHoldChoice)
    /// Calls `handler` after every change of the running config, a pin, a save or a setting, so the block reads
    /// it again.
    func observeBarChanges(_ handler: @escaping () -> Void)
}

/// The Bar block of the General tab: the Default Group pop-up, the Secondary Group pop-up with its caption while App
/// Group is the Default Group, the list of the apps with their own choice, the Go back pop-ups for the timer
/// and for the clicks, with their caption, and the holding-fn pop-up with its caption last. Each change
/// applies at once and is saved, with no Apply. The block reads the bar again when the tab appears, after
/// each change of its own, and after a pin or a save, so it shows what the bar does. It is one grid, which
/// the General tab puts in its form beside the name "Bar". Main thread only.
final class BarSettingsSection: NSObject {
    /// The rows of the grid, top to bottom, by their index.
    private enum Line: Int {
        case defaultGroup = 0
        case secondaryGroup, secondaryCaption, apps, goBack, goBackCaption
        case fnHold, fnHoldCaption
    }

    /// The grid of the block: the pop-up lines, the list in the middle, and the Go back lines at the bottom.
    private(set) lazy var view: NSGridView = makeGrid()

    /// The tag of the "never" item of the timer pop-up. Items get the tag 0 by default, which the separator has, so
    /// "never" takes a negative tag that no number of seconds has.
    private static let neverTag = -1
    /// The side of the group icons in the pop-ups, in points.
    private static let iconSide: CGFloat = 14
    /// The space between the controls of one line, and between the lines of the block: 8 pt, as the General form has.
    private static let gap: CGFloat = 8
    /// The extra space above the list block, so that it sits 12 pt below the line before it.
    private static let blockTopPadding: CGFloat = 4
    /// The words of the line under the Go back line.
    private static let goBackCaption = "A group you open from the bar goes back to the Default Group."

    /// What the block reads the bar from and sets it through.
    private let host: BarSettingsHost
    /// The list of the apps with their own choice, which the grid places under the Secondary Group line. It holds its
    /// changes until Save, and the General tab asks it about them when the user leaves the tab or quits.
    let appChoices: AppChoicesList
    /// The Default Group pop-up: the groups in config order, each with its icon, then App Group.
    private let defaultGroupPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The Secondary Group pop-up: the groups in config order, shown only while App Group is the Default Group.
    private let secondaryPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The caption under the Secondary Group pop-up: what the Secondary Group is for.
    private let secondaryCaption = BarSettingsSection.caption(SecondaryGroupPopUp.caption)
    /// Whether the Secondary Group lines show, which is while App Group is the Default Group.
    private var secondaryShown = false
    /// The timer pop-up: "after 5 seconds" to "after 60 seconds", a separator, and "never".
    private let timerPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The clicks pop-up: "or after 1 click", "or after 2 clicks" and "on the timer only". Dimmed while the timer is
    /// never.
    private let clicksPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The holding-fn pop-up: the groups in config order with their icons, a separator, then Next group.
    private let fnHoldPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The caption under the holding-fn pop-up, which says what the choice does. `reload` sets its words.
    private let fnHoldCaption = BarSettingsSection.caption("")
    /// The click choice to show while the timer is "never": the choice the block showed last with the clicks on, and
    /// 1 click until then. The file does not hold it while the timer is off, so the block keeps it for this run.
    private var keptChoice: ReturnClickChoice = .one

    /// Builds the block over `host` and reads the bar into it. The block observes the bar, so a pin or a save reads
    /// it again.
    init(host: BarSettingsHost) {
        self.host = host
        appChoices = AppChoicesList(host: host)
        super.init()
        configureControls()
        appChoices.controlAfterList = timerPopUp
        host.observeBarChanges { [weak self] in
            self?.reload()
        }
        reload()
    }

    /// Reads the block again from the running config and shows it: the Default Group and the Secondary Group, the list,
    /// the timer, the clicks and the holding-fn pop-up. Nothing is written here, and a value set in the
    /// controls sends no action.
    func reload() {
        let model = host.barSettings(keptChoice: keptChoice)
        keptChoice = model.clickChoice
        showDefaultGroup(model.defaultGroup)
        showSecondary(model.secondary)
        appChoices.reload()
        timerPopUp.selectItem(withTag: model.seconds ?? Self.neverTag)
        clicksPopUp.selectItem(at: ReturnClickChoice.allCases.firstIndex(of: model.clickChoice) ?? 0)
        clicksPopUp.isEnabled = model.clicksEnabled
        showFnHold(model.fnHold)
    }

    /// Lays the block out as a grid of four columns: the names of the lines in the first, the pop-ups beside them, and
    /// an empty last column that takes the spare width. The list block and the captions under the pop-ups span the
    /// columns from the pop-ups to the end. The Go back and holding-fn captions span all of them.
    /// The Secondary Group lines are hidden while App Group is off.
    private func makeGrid() -> NSGridView {
        let empty = NSGridCell.emptyContentView
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: DefaultGroupPopUp.label), defaultGroupPopUp, empty, empty],
            [NSTextField(labelWithString: SecondaryGroupPopUp.label), secondaryPopUp, empty, empty],
            [empty, secondaryCaption, empty, empty],
            [empty, appChoices.view, empty, empty],
            [NSTextField(labelWithString: "Go back"), timerPopUp, clicksPopUp, empty],
            [Self.caption(Self.goBackCaption), empty, empty, empty],
            [NSTextField(labelWithString: FnHoldPopUp.label), fnHoldPopUp, empty, empty],
            [fnHoldCaption, empty, empty, empty]
        ])
        grid.rowSpacing = Self.gap
        grid.columnSpacing = Self.gap
        for column in 0..<3 {
            grid.column(at: column).xPlacement = NSGridCell.Placement.leading
        }
        grid.column(at: 3).xPlacement = NSGridCell.Placement.fill
        grid.mergeCells(
            inHorizontalRange: NSRange(location: 1, length: 3),
            verticalRange: NSRange(location: Line.secondaryCaption.rawValue, length: 1))
        grid.mergeCells(
            inHorizontalRange: NSRange(location: 1, length: 3),
            verticalRange: NSRange(location: Line.apps.rawValue, length: 1))
        grid.mergeCells(
            inHorizontalRange: NSRange(location: 0, length: 4),
            verticalRange: NSRange(location: Line.goBackCaption.rawValue, length: 1))
        grid.mergeCells(
            inHorizontalRange: NSRange(location: 0, length: 4),
            verticalRange: NSRange(location: Line.fnHoldCaption.rawValue, length: 1))
        grid.cell(for: appChoices.view)?.xPlacement = NSGridCell.Placement.fill
        grid.row(at: Line.apps.rawValue).topPadding = Self.blockTopPadding
        grid.row(at: Line.fnHold.rawValue).topPadding = Self.blockTopPadding
        return grid
    }

    /// A caption line: 11 pt in the secondary colour.
    private static func caption(_ text: String) -> NSTextField {
        let caption = NSTextField(labelWithString: text)
        caption.font = NSFont.systemFont(ofSize: 11)
        caption.textColor = .secondaryLabelColor
        return caption
    }

    /// Wires the controls to the answers that set the bar, and fills the timer and the clicks with their items. The
    /// Default Group, Secondary Group and holding-fn items change with the bar, so `reload` fills them.
    private func configureControls() {
        defaultGroupPopUp.target = self
        defaultGroupPopUp.action = #selector(defaultGroupPicked(_:))
        defaultGroupPopUp.setAccessibilityLabel(DefaultGroupPopUp.label)
        secondaryPopUp.target = self
        secondaryPopUp.action = #selector(secondaryPicked(_:))
        secondaryPopUp.setAccessibilityLabel(SecondaryGroupPopUp.label)
        timerPopUp.target = self
        timerPopUp.action = #selector(returnPicked(_:))
        timerPopUp.setAccessibilityLabel("Go back, timer")
        addTimerItems()
        clicksPopUp.target = self
        clicksPopUp.action = #selector(returnPicked(_:))
        clicksPopUp.setAccessibilityLabel("Go back, clicks")
        for choice in ReturnClickChoice.allCases {
            clicksPopUp.addItem(withTitle: choice.title)
        }
        fnHoldPopUp.target = self
        fnHoldPopUp.action = #selector(fnHoldPicked(_:))
        fnHoldPopUp.setAccessibilityLabel(FnHoldPopUp.label)
        // The items say which of them are greyed, so the menus must not enable them again.
        for popUp in [defaultGroupPopUp, secondaryPopUp, fnHoldPopUp] {
            popUp.menu?.autoenablesItems = false
        }
    }

    /// The timer pop-up's items: one for each choice of seconds, tagged with the seconds, then a separator and "never".
    private func addTimerItems() {
        for seconds in ConfigDocument.returnSecondsChoices {
            timerPopUp.addItem(withTitle: BarSettingsModel.title(forSeconds: seconds))
            timerPopUp.lastItem?.tag = seconds
        }
        timerPopUp.menu?.addItem(NSMenuItem.separator())
        timerPopUp.addItem(withTitle: BarSettingsModel.title(forSeconds: nil))
        timerPopUp.lastItem?.tag = Self.neverTag
    }

    /// Lists the items of the Default Group pop-up, the groups with their icons and then App Group, and selects the
    /// choice that is the Default Group. The items are menu items, which keep two items with one title apart.
    private func showDefaultGroup(_ model: DefaultGroupPopUp) {
        defaultGroupPopUp.removeAllItems()
        for item in model.items {
            defaultGroupPopUp.menu?.addItem(Self.menuItem(for: item))
        }
        let index = defaultGroupPopUp.itemArray.firstIndex { item in
            (item.representedObject as? DefaultGroupChoice) == model.selected
        }
        if let index {
            defaultGroupPopUp.selectItem(at: index)
        }
    }

    /// The menu item of one Default Group item: a group with its icon, or App Group. The item carries the choice it
    /// makes, so that a pick reads it.
    private static func menuItem(for item: DefaultGroupItem) -> NSMenuItem {
        let menuItem: NSMenuItem
        switch item {
        case .group(let group):
            menuItem = NSMenuItem(title: group.menuTitle, action: nil, keyEquivalent: "")
            menuItem.isEnabled = !group.isDisabled
            menuItem.image = icon(for: group)
        case .appGroup:
            menuItem = NSMenuItem(title: DefaultGroupPopUp.appGroupTitle, action: nil, keyEquivalent: "")
        }
        menuItem.representedObject = item.choice
        return menuItem
    }

    /// Lists the groups in the Secondary Group pop-up, each with its icon, and selects the Secondary Group. Its lines
    /// are hidden when the model has no Secondary Group, which is while App Group is off.
    private func showSecondary(_ model: SecondaryGroupPopUp?) {
        secondaryShown = model != nil
        view.row(at: Line.secondaryGroup.rawValue).isHidden = !secondaryShown
        view.row(at: Line.secondaryCaption.rawValue).isHidden = !secondaryShown
        guard let model else {
            return
        }
        secondaryPopUp.removeAllItems()
        for group in model.groups {
            let item = NSMenuItem(title: group.menuTitle, action: nil, keyEquivalent: "")
            item.isEnabled = !group.isDisabled
            item.image = Self.icon(for: group)
            item.representedObject = group.view
            secondaryPopUp.menu?.addItem(item)
        }
        let index = secondaryPopUp.itemArray.firstIndex { item in
            (item.representedObject as? GroupID) == model.selected
        }
        if let index {
            secondaryPopUp.selectItem(at: index)
        }
    }

    /// Lists the items of the holding-fn pop-up: the groups with their icons, a separator, then Next group.
    /// It selects the choice that holding fn shows, and sets the caption that says what that choice does.
    private func showFnHold(_ model: FnHoldPopUp) {
        fnHoldPopUp.removeAllItems()
        for item in model.items {
            if case .nextGroup = item {
                fnHoldPopUp.menu?.addItem(NSMenuItem.separator())
            }
            fnHoldPopUp.menu?.addItem(Self.fnHoldMenuItem(for: item))
        }
        let index = fnHoldPopUp.itemArray.firstIndex { item in
            (item.representedObject as? FnHoldChoice) == model.selected
        }
        if let index {
            fnHoldPopUp.selectItem(at: index)
        }
        fnHoldCaption.stringValue = model.caption
    }

    /// The menu item of one holding-fn item: a group with its icon, or Next group with no icon. The item
    /// carries the choice it makes, so that a pick reads it.
    private static func fnHoldMenuItem(for item: FnHoldItem) -> NSMenuItem {
        let menuItem: NSMenuItem
        switch item {
        case .group(let group):
            menuItem = NSMenuItem(title: group.menuTitle, action: nil, keyEquivalent: "")
            menuItem.isEnabled = !group.isDisabled
            menuItem.image = icon(for: group)
        case .nextGroup:
            menuItem = NSMenuItem(title: FnHoldPopUp.nextGroupTitle, action: nil, keyEquivalent: "")
        }
        menuItem.representedObject = item.choice
        return menuItem
    }

    /// The icon of a group in a pop-up: the first of its symbol names the system knows, or none.
    private static func icon(for group: ViewMenuItem) -> NSImage? {
        GroupSymbolImage.firstTemplate(
            among: group.symbolCandidates, pointSize: iconSide, description: group.title)
    }

    /// A pick in the Default Group pop-up chooses the item's choice: App Group, or one group.
    @objc private func defaultGroupPicked(_ popUp: NSPopUpButton) {
        guard let choice = popUp.selectedItem?.representedObject as? DefaultGroupChoice else {
            return
        }
        host.chooseDefaultGroup(choice)
        reload()
    }

    /// A group picked in the Secondary Group pop-up is set as the main view of the whole bar.
    @objc private func secondaryPicked(_ popUp: NSPopUpButton) {
        guard let id = popUp.selectedItem?.representedObject as? GroupID else {
            return
        }
        host.setMainView(id)
        reload()
    }

    /// A pick in the holding-fn pop-up sets the choice that holding fn shows: one group, or the next group.
    @objc private func fnHoldPicked(_ popUp: NSPopUpButton) {
        guard let choice = popUp.selectedItem?.representedObject as? FnHoldChoice else {
            return
        }
        host.setFnHold(choice)
        reload()
    }

    /// A pick in the timer or the clicks pop-up sets the two return settings that the pop-ups show together. "Never"
    /// keeps the seconds the running config holds, since the policy takes them from `current`
    /// (`BarSettingsModel.policy`).
    @objc private func returnPicked(_ popUp: NSPopUpButton) {
        let policy = BarSettingsModel.policy(
            seconds: shownSeconds, choice: shownChoice, current: host.returnSeconds)
        host.setReturn(policy)
        reload()
    }

    /// The seconds the timer pop-up shows, or nil while it shows "never".
    private var shownSeconds: Int? {
        guard let tag = timerPopUp.selectedItem?.tag, tag != Self.neverTag else {
            return nil
        }
        return tag
    }

    /// The click choice the clicks pop-up shows. While the clicks are dimmed it shows the kept choice.
    private var shownChoice: ReturnClickChoice {
        let choices = ReturnClickChoice.allCases
        let index = clicksPopUp.indexOfSelectedItem
        return choices.indices.contains(index) ? choices[index] : keptChoice
    }
}
