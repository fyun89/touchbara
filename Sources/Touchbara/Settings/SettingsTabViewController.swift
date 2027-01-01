import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The tabs of the Settings window: one toolbar tab per `SettingsTab`, in the order of the cases, each with the view
/// controller of its tab file, and the tab the user chose last remembered in user defaults. The window title is the
/// name of the tab that shows. A pick away from a tab that holds a change the bar has not got is stopped and asked
/// about first, and the tab changes only once the answer says the change is settled. Main thread only.
final class SettingsTabViewController: NSTabViewController {
    /// The size of the content a tab shows when it holds no size of its own, such as Integrations. The width is the
    /// same for every tab. The General tab has a height of its own (`GeneralSettingsViewController.contentSize`), and
    /// a tab with a height of its own sets its `preferredContentSize`.
    static let contentSize = NSSize(width: 760, height: 365)
    /// What the Appearance tab takes from the app. It is handed on when that tab is built and is held for
    /// the life of the window, which is kept after it closes, so the tab never touches the config owner.
    private let appearanceHost: AppearanceSettingsHost
    /// What the General tab's Bar block takes from the app. It is handed on when that tab is built and is held for the
    /// life of the window, so the tab never touches the config owner.
    private let barHost: BarSettingsHost
    /// What the General tab's Updates row takes from the updater. It is handed on when that tab is built and is held
    /// for the life of the window, like the bar host.
    private let updates: UpdateControlling
    /// The one Dock change of the app, which the General tab's Dock row starts and reads. It is handed on when that tab
    /// is built and is held for the life of the window, like the updater.
    private let dock: DockChanger
    /// The prompt that shows the failure alert of a Dock change, which the General tab's Dock row shows as a sheet on
    /// the Settings window. It is handed on when that tab is built and is held for the life of the window.
    private let dockPrompt: DockPrompt
    /// What the Advanced tab's switch and the Functions tab's Run Script rows take from the script side.
    private let scripts: ScriptSettingsHost
    /// The Functions session the Functions tab edits and the question before leaving it reads. It is kept here because
    /// the tab is built with it and because the changes of that draft are what makes the pick a question.
    let functions: FunctionsSessionController
    /// Opens the config folder, handed on to the Functions tab, which is the one tab that offers it.
    private let openConfigFolder: () -> Void
    /// True while a question about leaving the tabs is up on the Settings window as a sheet, the Functions
    /// question or the Appearance one. It is set right before a question begins and dropped as the first
    /// thing the answer does, so the quit rule can tell a waiting question from any other sheet.
    var isAskingToLeave = false
    /// True only while the window itself chooses a tab, after the user's answer to a leave question or to show the
    /// line of the apps list under its question. A pick of the user leaves it false, so `tabView(_:shouldSelect:)`
    /// lets the window's own choice through without asking it again.
    var isSelectingWithoutAsking = false
    /// True from the moment the General tab is chosen until the choice has returned. The tab view hands the focus back to
    /// the control it remembers for a tab when that tab is chosen, and the window needs to know a choice is under way, so
    /// that a remembered control below the fold does not scroll the tab (`GeneralSettingsViewController.grantedFocus`).
    private(set) var isChoosingGeneralTab = false

    /// Builds the tabs over the Functions session `functions`, which the Functions tab edits and the window asks about
    /// before the tab is left, over `appearanceHost`, which the Appearance tab takes the look and the way to apply it
    /// from, over `barHost`, which the General tab's Bar block reads the Default Group and the list from, over
    /// `updates`, which the General tab's Updates row reads, and over `dock` and `dockPrompt`, which the General tab's
    /// Dock row changes the Dock with and shows its failure with. The tabs are added in `viewDidLoad`, since the view
    /// is loaded only when the window shows them.
    init(
        functions: FunctionsSessionController, openConfigFolder: @escaping () -> Void,
        appearanceHost: AppearanceSettingsHost, barHost: BarSettingsHost, scripts: ScriptSettingsHost,
        updates: UpdateControlling, dock: DockChanger, dockPrompt: DockPrompt
    ) {
        self.functions = functions
        self.openConfigFolder = openConfigFolder
        self.appearanceHost = appearanceHost
        self.barHost = barHost
        self.scripts = scripts
        self.updates = updates
        self.dock = dock
        self.dockPrompt = dockPrompt
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("SettingsTabViewController is created in code only")
    }

    /// Builds the toolbar tabs and opens on the tab the user chose last. The stored tab is read before the tabs are
    /// added: adding the first tab selects it, and the selection writes the stored value away before it is read.
    override func viewDidLoad() {
        super.viewDidLoad()
        tabStyle = .toolbar
        let opening = openTabIndex
        addTabItems()
        selectedTabViewItemIndex = opening
    }

    /// One tab per case of `SettingsTab`, in case order: the tab's title and symbol are the label and the icon of
    /// its toolbar button, and its raw value is the identifier the stored tab is matched with. The view controller is
    /// named after the tab too, since the window shows the name of the tab that shows.
    private func addTabItems() {
        for tab in SettingsTab.allCases {
            let controller = viewController(for: tab)
            controller.title = tab.title
            let item = NSTabViewItem(viewController: controller)
            item.label = tab.title
            item.image = NSImage(systemSymbolName: tab.symbolName, accessibilityDescription: tab.title)
            item.identifier = tab.rawValue
            addTabViewItem(item)
        }
    }

    /// The index of the tab the window opens on: the tab stored in user defaults, or General when nothing usable is
    /// stored. The tabs are added in case order, so the case order is the index.
    private var openTabIndex: Int {
        let stored = UserDefaults.standard.string(forKey: SettingsTab.lastTabKey)
        return SettingsTab.allCases.firstIndex(of: SettingsTab.resolve(stored: stored)) ?? 0
    }

    /// The view controller of one tab. This is the one place that names the tab files. The General tab is built
    /// with the bar host, the updater and the Dock change, the Appearance tab with the appearance host, and the
    /// Functions tab with the session it edits and the action that opens the config folder, since those are the only
    /// tabs that take something from the app.
    func viewController(for tab: SettingsTab) -> NSViewController {
        switch tab {
        case .general:
            return GeneralSettingsViewController(
                host: barHost, updates: updates, dock: dock, dockPrompt: dockPrompt)
        case .appearance:
            return AppearanceSettingsViewController(host: appearanceHost)
        case .functions:
            return FunctionsSettingsViewController(
                session: functions, openConfigFolder: openConfigFolder, scripts: scripts)
        case .integrations:
            return IntegrationsSettingsViewController()
        case .advanced:
            return AdvancedSettingsViewController(scripts: scripts)
        }
    }

    /// The size of the content of the tab that shows now: the `preferredContentSize` of the view controller of the
    /// selected tab, and `contentSize` when that tab holds no size of its own, or when no tab is selected. The own
    /// view of the shown tab is loaded first, since a tab sets its preferred size in `loadView`, which runs only
    /// with the view of that tab and not with the view of the tabs.
    var selectedContentSize: NSSize {
        let index = selectedTabViewItemIndex
        guard tabViewItems.indices.contains(index), let controller = tabViewItems[index].viewController else {
            return Self.contentSize
        }
        _ = controller.view
        let preferred = controller.preferredContentSize
        return preferred == .zero ? Self.contentSize : preferred
    }

    /// The view controller of the General tab, which the window fits to its screen and scrolls, or nil until the tabs
    /// are built.
    var generalController: GeneralSettingsViewController? {
        tabViewItems.lazy.compactMap { $0.viewController as? GeneralSettingsViewController }.first
    }

    /// True when the General tab is the tab that shows now. False for every other tab, and while no tab is selected.
    var showsGeneralTab: Bool {
        let index = selectedTabViewItemIndex
        guard tabViewItems.indices.contains(index) else { return false }
        return tabViewItems[index].viewController is GeneralSettingsViewController
    }

    /// The tab the user wants to go to, asked before the switch happens. The answer of the super is the
    /// first word: when it refuses, no tab is chosen. A pick away from a tab that holds a change the bar has not got is
    /// stopped here and asked about first, and the wanted tab is chosen once the answer says the change is settled.
    /// That second choice comes back through this method and goes through, since it is the window that chose it and
    /// not the user (`isSelectingWithoutAsking`). When the pick leaves the shown tab, an open name edit of the
    /// Functions tab ends first, so the question sees a name still being typed as the draft will hold it.
    override func tabView(_ tabView: NSTabView, shouldSelect tabViewItem: NSTabViewItem?) -> Bool {
        guard super.tabView(tabView, shouldSelect: tabViewItem) else { return false }
        guard !isSelectingWithoutAsking else { return true }
        guard let wanted = tabViewItem, wanted !== tabView.selectedTabViewItem else { return true }
        functions.settlePendingEdit()
        guard needsLeaveQuestion else { return true }
        guard let window = tabView.window else {
            Log.app.error("No window to show the leave question on, so the tab stays where it is")
            return false
        }
        // The toolbar lights the pressed tab at once, so the highlight goes back to the tab that shows while the
        // question is up: the user is still on it.
        highlightShownTab(on: tabView)
        confirmLeaving(on: window) { [weak self, weak tabView] in
            guard let self, let tabView else { return }
            self.selectWithoutAsking(wanted, in: tabView)
        }
        return false
    }

    /// Chooses `item` in `tabView` with no leave question asked of it, for the tab the window itself picks: the wanted
    /// tab after the answer to a leave question, and the General tab that shows the apps list's line under its
    /// question. The flag is up for the choice alone, since the delegate runs for every selection and the stop the
    /// question is about still stands afterwards, so the same question would come back around.
    func selectWithoutAsking(_ item: NSTabViewItem, in tabView: NSTabView) {
        isSelectingWithoutAsking = true
        defer { isSelectingWithoutAsking = false }
        tabView.selectTabViewItem(item)
    }

    /// Puts the toolbar's highlight back on the tab that shows, from the identifier that tab item carries, so the tab
    /// bar keeps saying where the user is while the question about the change is up.
    func highlightShownTab(on tabView: NSTabView) {
        let shown = tabView.selectedTabViewItem
        guard let identifier = shown?.identifier as? String else { return }
        tabView.window?.toolbar?.selectedItemIdentifier = NSToolbarItem.Identifier(rawValue: identifier)
    }

    /// Marks whether the choice that is starting is the choice of the General tab, from its start until
    /// `tabView(_:didSelect:)` ends it. It comes after the question of `tabView(_:shouldSelect:)` has let the pick
    /// through, and before the tab is shown and its focus handed back.
    override func tabView(_ tabView: NSTabView, willSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, willSelect: tabViewItem)
        isChoosingGeneralTab = tabViewItem?.viewController is GeneralSettingsViewController
    }

    /// Stores the tab the user chose, so the next open shows it again, and titles the window with it: the title of
    /// the window is the name of the tab that shows. It also ends the choice of the General tab that `willSelect` began.
    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        isChoosingGeneralTab = false
        tabView.window?.title = tabViewItem?.label ?? ""
        guard let identifier = tabViewItem?.identifier as? String else { return }
        UserDefaults.standard.set(identifier, forKey: SettingsTab.lastTabKey)
    }
}
