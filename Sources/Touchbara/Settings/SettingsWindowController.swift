import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The Settings window of the app: one window, built on the first show and kept alive after it closes, so choosing
/// Settings again brings this same window to the front instead of opening a second copy. The app is a menu bar app,
/// so closing the window leaves the app running. The window asks before it loses a change (`SettingsWindow`), and this
/// controller is its delegate for what the window does not do itself: it tells the Functions session when its tab
/// comes and goes. It also answers a quit, which questions the window's drafts and reads the sheet it
/// shows, and never builds the window to answer one: with no window every answer says nothing is held.
/// Main thread only.
final class SettingsWindowController: NSObject, NSWindowDelegate {
    /// The name the window's frame is saved under.
    private static let frameAutosaveName = "TouchbaraSettings"
    /// The Functions session the tabs edit. The window tells it when the tab comes on screen and when the window goes.
    private let functions: FunctionsSessionController
    /// Opens the config folder, handed on to the tabs, which build the Functions tab with it.
    private let openConfigFolder: () -> Void
    /// What the Appearance tab takes from the app. It is held for the life of the window, which outlives every show,
    /// and is handed to the tabs when the window is built.
    private let appearanceHost: AppearanceSettingsHost
    /// What the General tab's Bar block takes from the app. It is held for the life of the window, which outlives every
    /// show, and is handed to the tabs when the window is built.
    private let barHost: BarSettingsHost
    /// What the General tab's Updates row takes from the updater. It is held for the life of the window, which
    /// outlives every show, and is handed to the tabs when the window is built.
    private let updates: UpdateControlling
    /// The one Dock change of the app, which the General tab's Dock row starts and reads. It is held for the life of
    /// the window, like the updater, and is handed to the tabs when the window is built.
    private let dock: DockChanger
    /// The prompt that shows the failure alert of a Dock change, which the General tab's Dock row shows as a sheet. It
    /// is held for the life of the window and is handed to the tabs when the window is built.
    private let dockPrompt: DockPrompt
    /// What the Advanced tab and the Functions tab's Run Script rows take from the script side. It is held for the life
    /// of the window, like the hosts above.
    private let scripts: ScriptSettingsHost
    /// The one window of the app, and nil until the first show.
    private var window: SettingsWindow?
    /// The observer that lets a quit through every sheet, held for the life of this controller, which
    /// outlives every show. It goes on when the one window is built, and the window is built once.
    private var sheetObserver: NSObjectProtocol?

    /// Builds the controller over the Functions session `functions`, the action `openConfigFolder`, the hosts
    /// `appearanceHost` and `barHost`, the updater `updates`, and the Dock change `dock` with the prompt `dockPrompt`
    /// that shows its failure. The window's tabs are built with all of them on the first show, so the tabs edit one
    /// session and take the look, the bar settings, the updater and the Dock change from their hosts.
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
        super.init()
    }

    /// Activates the app and brings the window to the front on the tab it showed last. The window is built on the
    /// first call and kept afterwards. The session hears of the tab only when the tab that shows is Functions, since
    /// that is when the tab loads the file and holds the editing.
    func show() {
        let window = makeWindow()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        if isFunctionsTabShown(window) {
            functions.tabShown()
        }
    }

    /// The one window, built here on the first call. Its frame is remembered under the autosave name, and a window
    /// with no saved frame, which is the first show on this Mac, starts in the upper third of the bar's display. The
    /// window's delegate is this controller, which hears when the window goes.
    private func makeWindow() -> SettingsWindow {
        if let window {
            return window
        }
        let tabs = SettingsTabViewController(
            functions: functions, openConfigFolder: openConfigFolder, appearanceHost: appearanceHost,
            barHost: barHost, scripts: scripts, updates: updates, dock: dock, dockPrompt: dockPrompt)
        let window = SettingsWindow(tabs: tabs)
        // The sheet allowance goes on with the one window, since a window never built never shows a sheet
        // either. The observer watches every sheet of the app, so it is put on here, once.
        watchForSheets()
        window.delegate = self
        // The autosave name remembers this window's frame from here on.
        _ = window.setFrameAutosaveName(Self.frameAutosaveName)
        // Nothing saved means no frame to restore, so this is the first show: the window starts where a first open
        // goes, and not in the middle of the screen.
        if !window.setFrameUsingName(Self.frameAutosaveName) {
            placeOnFirstShow(window)
        }
        self.window = window
        return window
    }

    /// Where the window starts on the first show: horizontally centred on the bar's display and vertically in the
    /// upper third of it, with the room the menu bar needs kept free above. When there is no bar's display, the lid
    /// closed or a display mirrored, the window starts in the middle of the screen.
    private func placeOnFirstShow(_ window: SettingsWindow) {
        guard let display = ActiveDisplayReader.barDisplay() else {
            window.center()
            return
        }
        // The size read here is the size the window has once it is shown: the toolbar of the tabs sits in the title
        // bar area, so a window that has not laid out yet would be placed on a frame that is too small and would grow
        // after it was placed. The layout runs here, before the size is read.
        window.contentView?.layoutSubtreeIfNeeded()
        let frame = SettingsWindowPlacement.frame(size: window.frame.size, on: display.frame)
        window.setFrame(BarGeometry.appKitFrame(for: frame), display: true)
    }

    /// True when the window shows the Functions tab now: the selected tab item stands at the place Functions holds among
    /// the cases of `SettingsTab`, since the tabs are added in case order. The content view controller of the window is
    /// the tabs; anything else is no Functions tab.
    private func isFunctionsTabShown(_ window: SettingsWindow) -> Bool {
        guard let tabs = window.contentViewController as? SettingsTabViewController else { return false }
        guard let index = SettingsTab.allCases.firstIndex(of: .functions) else { return false }
        return tabs.selectedTabViewItemIndex == index
    }

    /// Which kind of sheet the window shows now, for the quit rule: `.none` while there is no window, since a
    /// window that was never built shows no sheet, and the tabs' answer once there is one. Nothing is built
    /// here, so a quit cannot open the window to look at it.
    var quitSheet: QuitSheet {
        guard let tabs = window?.contentViewController as? SettingsTabViewController else { return .none }
        return tabs.quitSheet
    }

    /// The Appearance draft holder for the quit rule: the tab that shows now, when it is the Appearance tab. Nil while
    /// there is no window, or while another tab shows, since the quit asks about the look only from its own tab. Like
    /// `quitSheet`, it builds nothing and changes nothing.
    var shownAppearanceHolder: SettingsDraftHolding? {
        guard let tabs = window?.contentViewController as? SettingsTabViewController else { return nil }
        return tabs.shownDraftHolder() as? AppearanceSettingsViewController
    }

    /// The apps list's holder for the quit rule: the General tab, whichever tab shows, since the list keeps its changes
    /// while another tab is up. Nil while there is no window. Like the holder above, it builds nothing.
    var appChoicesHolder: SettingsDraftHolding? {
        guard let tabs = window?.contentViewController as? SettingsTabViewController else { return nil }
        return tabs.appChoicesHolder()
    }

    /// Brings the window to the front so the user sees the window a quit question is about: a window in
    /// the Dock comes down out of it first, and the window is then made key and front. Nothing happens
    /// while there is no window, since a quit has no right to build one. The tab stays where it is and the
    /// Functions session hears of nothing, since this only moves a window the user is already in.
    func bringToFrontForQuit() {
        guard let window else { return }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
    }

    /// Gives the key state back to the window once a quit has finished with it, so the window the user was
    /// working in is in front again. Nothing happens while there is no window, while the window is closed or
    /// not on screen, or while it is miniaturized, since bringing back one the user put away fights them.
    func returnKeyAfterQuit() {
        guard let window, window.isVisible, !window.isMiniaturized else { return }
        window.makeKeyAndOrderFront(nil)
    }

    /// Watches every sheet that begins over any window of the app, so no sheet ends the app behind this
    /// rule's back. The token is held for the life of this controller, and the block holds nothing of it,
    /// as `AppearanceSettingsViewController.watchKeyWindow` holds its own. The object is nil, so a sheet
    /// begun over another sheet is seen too. The window is built once, so this runs once.
    private func watchForSheets() {
        sheetObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willBeginSheetNotification, object: nil, queue: nil
        ) { notification in
            guard let owner = notification.object as? NSWindow else { return }
            // The notification is posted before the sheet is attached, so the walk runs on the next turn of
            // the main queue, when the sheet is on its window and can be followed.
            DispatchQueue.main.async {
                Self.allowTerminationThroughSheets(of: owner)
            }
        }
    }

    /// Puts the sheets of `window` in the chain of attached sheets in order, first this window's own sheet
    /// and then each sheet of that one, so a quit reaches the app delegate whichever sheet is up. A sheet or
    /// a modal window stops the app from ending without asking the delegate, unless its
    /// `preventsApplicationTerminationWhenModal` is false (Apple's AppKit documentation), and the quit rule
    /// must always be asked, since it cancels some quits and lets others go on. Setting the allowance on
    /// every sheet in the chain is what leaves both kinds of answer open.
    private static func allowTerminationThroughSheets(of window: NSWindow) {
        var sheet = window.attachedSheet
        while let current = sheet {
            current.preventsApplicationTerminationWhenModal = false
            sheet = current.attachedSheet
        }
    }

    /// The window went away. A name still being edited in the list is settled first, as the leave question settles
    /// it: a name the group may take reaches the draft, and any other name goes back. Then the session lets the file
    /// go and drops the draft it may drop; a dirty draft is kept, so a settled name is not lost.
    func windowWillClose(_ notification: Notification) {
        functions.settlePendingEdit()
        functions.tabHidden()
    }

    /// The window came to the front on the Functions tab, so the tab reads the Applications folders again, since an app
    /// may have been installed or removed while the window was away.
    func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? SettingsWindow, isFunctionsTabShown(window) else { return }
        functions.windowBecameKey()
    }
}
