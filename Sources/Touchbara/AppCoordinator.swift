import AppKit
import CoreGraphics
import TouchbaraCore
import TouchbaraSystem

/// Wires the services, the bar and the menu together. It starts and stops everything, runs the timers,
/// and keeps what is not the bar's content: the reservation, the full screen and hidden rules, the
/// display choice, the popup, the mirror and the menu. One of the timers is the 0.2 s tick that returns
/// a temporary view of the bar to the main view. What the bar shows is `BarContentController`'s.
/// The work itself is done by the services. Main thread only.
final class AppCoordinator {
    private let config: ConfigService
    private let reservation: ReservationService
    private let nudge: WindowNudgeService
    private let accessor = FocusedWindowAccessor()
    /// The side mini screen. Built with the accessor's gate, and started and stopped with the app.
    private let miniScreen: MiniScreenController
    /// Stops the mini screen on sleep, session resign or lock, and starts it again on wake or unlock.
    private lazy var miniScreenPause = MiniScreenSessionPause(
        stopMiniScreen: { [weak self] in self?.miniScreen.stopSilently() },
        startMiniScreen: { [weak self] in self?.miniScreen.start() })
    private let mirror = MirrorService()
    private let settings = SettingsService()
    /// Runs the buttons' actions. Its press guard reads the app in front through `frontApp` for each press.
    private let dispatcher: ActionDispatcher
    /// The script side of the script buttons: the switch, the one runner and the running lines. Built once at launch.
    private let scripts: ScriptButtons
    /// Watches the app in front, so the bar shows the buttons of the app that is in front now. It is also the read of
    /// the app in front that the press guard makes.
    private let frontApp: FrontAppWatcher
    private let fnKey = FnKeyWatcher()
    private let panel = BarPanelController()
    /// Edit mode owns the draft of the group being edited. The popup shows that draft above the bar.
    private let edit: EditModeController
    /// Raises the notices a save did not reach: Edit Bar's saves and the Functions tab's saves alike.
    private let notifier: ConfigNotifier
    /// The updater that the app started at launch. The status menu reads its found update and runs its check.
    private let updates: UpdateControlling
    /// The one Dock change of the app, shared with the launch offer. The Settings Dock row starts a change through it.
    private let dock: DockChanger
    /// The prompt that shows the Dock change's failure alert. The Settings Dock row shows the alert through it.
    private let dockPrompt: DockPrompt
    /// The session of the Settings > Functions tab: the draft both lists read, and the lock that keeps it and
    /// Edit Bar from editing config.json at once. Built on the first ask, which the menu makes by reading
    /// the lock, so the two never hold the file together.
    private lazy var functions = FunctionsSessionController(
        draft: FunctionsDraft(
            fileURL: AppSupportPaths.configFile, access: config.access, owner: config.owner,
            // The config in memory is the one Edit Bar starts from, so the tab starts from the same one without a file.
            inMemory: { [unowned self] in self.config.config }),
        notifier: notifier,
        shownGroup: { [unowned self] in self.content.visibleGroup },
        barWidth: { [unowned self] in self.content.barWidth },
        onSaved: { [unowned self] in self.functionsSaved() },
        finishEditBar: { [unowned self] in self.finishEditing() })
    /// The popup is built on the first edit, and its tiles always show their titles: "Show labels" is about the bar's
    /// buttons, and the popup stays as it is when the look changes. So no later setting reaches its tiles.
    private lazy var popup = EditPopupController(
        commands: edit, editor: edit, context: makeContext(labelsOn: true), barHeight: barHeight)
    /// The Settings window, which holds the General, Appearance and Functions tabs. Built on the first ask and kept, so
    /// there is never a second copy of it.
    private lazy var settingsWindow = SettingsWindowController(
        functions: functions, openConfigFolder: { [unowned self] in self.openConfigFolder() },
        appearanceHost: self, barHost: self, scripts: scripts, updates: updates, dock: dock,
        dockPrompt: dockPrompt)
    /// What the bar shows: the group it shows and the layer that draws it. Built on the first ask, so
    /// that its context comes from `context`, the one the popup reads too.
    private lazy var content = BarContentController(
        config: config, edit: edit, panel: panel, barWidth: 0, barHeight: barHeight,
        makeContext: { [unowned self] in self.context },
        onSelectAccepted: { [unowned self] in self.mirror.leave() },
        isScriptRunning: { [unowned self] in self.scripts.isAnyRunning })
    /// Decides a quit: it asks about the open drafts and the unapplied look, then answers the request.
    /// Built on the first quit, which reads `functions` and `settingsWindow`, so that first read
    /// builds the Functions session and the Settings window controller as well. The window itself is not
    /// built: only `SettingsWindowController.show()` builds it, and the quit reads it through accessors.
    private lazy var quitController = QuitController(
        edit: edit, functions: functions, settings: settingsWindow,
        fileProblem: { [unowned self] in self.fileProblem },
        // The popup is lazy and is only built here while an edit is open, and the key goes back only while
        // the popup is on screen, which is while editing with the bar not hidden.
        returnKeyToEditBar: { [unowned self] in
            guard self.edit.isEditing, !self.barHidden else { return }
            self.popup.returnKey()
        })
    private let signals = SignalShutdown()
    /// The mirror's switch button. The mirror is unreachable, so this bar is never on screen.
    private let mirrorBar = MirrorBarView(
        switchTitle: "Function Keys",
        switchSymbol: SymbolImage.make(named: "keyboard", description: "Function keys"))
    private var currentRow: CGRect = .zero
    private var timers: [RepeatingTimer] = []
    /// The notification observers, each with the center that issued it, so that shutdown can remove them.
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var statusItem: StatusItemController?
    private var isShutDown = false
    /// Whether a full screen window hides the bar, on the bar's display. It starts hidden, so the first check decides when
    /// the bar shows. The bar is also hidden when there is no bar display; see `barHidden`.
    private var fullScreen = FullScreenVisibility()
    /// The display the bar is drawn on, as the last tick chose it. Nil when there is none: the lid is closed, or the built-in
    /// display is mirrored.
    private var barDisplay: ActiveDisplay?
    /// The bar's scale, as the last tick chose it: 1 at full size, and smaller on a display narrower than 1512 points.
    /// It keeps its value while there is no bar display.
    private var barScale = BarScale.full
    /// TEMP-SCALE: the test value of the bar scale, read once at launch. Set it with
    /// `defaults write dev.touchbara.app barScaleTest -float 0.75` (or 0.85), then reopen the app. Removed with the setting.
    private let testScale: Double? = UserDefaults.standard.object(forKey: "barScaleTest") as? Double
    /// The last readable AXFullScreen flag of the focused window, kept for one tick when a read gives no value.
    private var flagCarry = FullScreenFlagCarry()

    /// The coordinator is built only after the launch flow has decided where the run starts, so it takes the config
    /// service that flow produced and loads nothing of its own. It takes the updater that the app started at launch,
    /// and the Dock change and its failure prompt that the Settings Dock row uses.
    init(
        config service: ConfigService, notifier: ConfigNotifier, updates: UpdateControlling,
        dock: DockChanger,
        dockPrompt: DockPrompt
    ) {
        nudge = WindowNudgeService(accessor: accessor)
        miniScreen = MiniScreenController(gate: accessor.gate)
        config = service
        self.notifier = notifier
        self.updates = updates
        self.dock = dock
        self.dockPrompt = dockPrompt
        // Edit mode reads config.json through the launch gate, so a blocked start blocks Edit Bar too, and it
        // saves config.json through the config owner, the one writer of the file after launch.
        // One set of app command buttons serves the presses and the Edit Bar tiles, so both read the same keys.
        let appCommands = AppCommandButtons.live()
        edit = EditModeController(
            access: service.access, owner: service.owner, notifier: notifier, appCommands: appCommands)
        // The bar's ground takes the applied look before anything is built, so the first bar is drawn in it.
        panel.setAppearance(service.owner.document.appearance)
        reservation = ReservationService(barHeight: service.config.barHeight)
        // One watcher serves the bar and the press guard, so both read the app in front the same way.
        let watcher = FrontAppWatcher()
        frontApp = watcher
        dispatcher = ActionDispatcher(frontmost: { watcher.frontmostApp() }, appCommands: appCommands)
        scripts = ScriptButtons(defaults: UserDefaults.standard)
        wire()
    }

    /// Starts the app: recovers from a crash, applies the row, shows the bar, and starts the timers.
    func start() {
        // Armed first: the first reservation step changes the Dock, so a shutdown signal from here on must restore it.
        // A signal never asks: it closes an open quit alert and then asks AppKit to terminate.
        signals.install { [unowned self] in self.quitController.signalArrived() }
        NudgerPreference.register()
        mirror.recoverLeftover()
        tickReservation()
        // The first check shows the bar, so the bar never flashes over a full screen app at launch.
        refreshFullScreen()
        startTimers()
        fnKey.start()
        // The watcher reports nothing for its first read, so the bar is told the app in front here, once at launch.
        frontApp.start()
        let launchBundleID = frontApp.bundleID
        content.frontAppChanged(launchBundleID, runningName: AppCoordinator.runningName(of: launchBundleID))
        observeSystemEvents()
        miniScreen.start()
        statusItem = StatusItemController(snapshot: { [unowned self] in self.snapshot() }, actions: self)
    }

    /// Restores the Dock's rect and the Touch Bar status, and hides the bar. Safe to call more than once. A
    /// draft still open is saved on the way out: Edit Bar's and the Functions tab's alike. A shutdown signal
    /// reaches this with its draft unsaved, so the save stays; a quit that asked has settled its drafts first
    /// and finds nothing here to write.
    func shutdown() {
        guard !isShutDown else { return }
        isShutDown = true
        // A draft that is still open is saved before the mirror and the Dock are restored, in Edit Bar and in
        // the Functions tab alike.
        edit.exitForSystem()
        functions.saveForSystem()
        timers.removeAll()
        for (center, token) in observers {
            center.removeObserver(token)
        }
        observers.removeAll()
        fnKey.stop()
        frontApp.stop()
        miniScreen.stop()
        mirror.leave()
        reservation.restoreOnQuit(barDisplay: ActiveDisplayReader.barDisplay())
        panel.hide()
    }

    /// What the app delegate answers when the app is about to terminate. After shutdown there is nothing
    /// left to ask, so it terminates; otherwise the quit controller decides.
    func terminationReply() -> NSApplication.TerminateReply {
        guard !isShutDown else { return .terminateNow }
        return quitController.reply()
    }

    /// Settings applied a new look: the bar takes it at once. The ground is built from the appearance the owner
    /// now holds, and the bar is rebuilt on top of it. The auto-return clock and the pin are brought in step
    /// with the config too, since a settings write can change them. An open Edit Bar refreshes its popup as
    /// well, since the selected tab takes the bar's ground.
    func appearanceChanged() {
        panel.setAppearance(config.owner.document.appearance)
        content.settingsChanged()
        if edit.isEditing {
            editChanged()
        }
    }

    /// The bar's height in points at full size, from the config. The bar is drawn at its scale of this height.
    private var barHeight: CGFloat {
        config.config.barHeight
    }

    /// True while the bar is not shown: a full screen window covers its display, or there is no display to show it on.
    /// The launch offer for the Dock setup reads it too, so the offer and the bar agree.
    var barHidden: Bool {
        BarHiddenRule.isHidden(barDisplay: barDisplay, fullScreenCovered: fullScreen.isCovered)
    }

    /// Tells the mini screen where the bar is, or that the bar is hidden. The display and the row are top-left
    /// global points, which the mini screen takes as they are.
    private func reportBarToMiniScreen() {
        miniScreen.setBar(
            MiniScreenBar.reported(display: barDisplay?.frame, row: currentRow, isHidden: barHidden))
    }

    private var context: BarItemContext {
        makeContext(labelsOn: config.owner.document.appearance.labels)
    }

    /// The context the item views read. The owner holds the applied appearance, so the labels and the ground follow
    /// the last Apply and not a draft. The caller says whether the labels show, since the popup always shows titles.
    private func makeContext(labelsOn: Bool) -> BarItemContext {
        let appearance = config.owner.document.appearance
        return BarItemContext(
            actions: dispatcher, settings: settings, groups: config.config.groups,
            labelsOn: labelsOn, groundColour: GroundColour.colour(for: appearance), scripts: scripts)
    }

    /// The name the running app with the bundle id `bundleID` reports for itself. The pin's words use it for an app
    /// with no preset. Nil when no app is in front, or none is running with that id.
    static func runningName(of bundleID: String?) -> String? {
        guard let bundleID else { return nil }
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.localizedName
    }

    private func wire() {
        dispatcher.onSwitchGroup = { [weak self] id in self?.content.switchToGroup(id) }
        scripts.onRedraw = { [weak self] in self?.content.scriptsChanged() }
        scripts.onProblem = { [weak self] text in self?.dispatcher.showProblem(text) }
        frontApp.onChange = { [weak self] bundleID in
            self?.content.frontAppChanged(bundleID, runningName: AppCoordinator.runningName(of: bundleID))
        }
        edit.onChange = { [weak self] in self?.editChanged() }
        edit.onLeave = { [weak self] layer, layout, fileWritten in
            self?.editEnded(layer: layer, layout: layout, fileWritten: fileWritten)
        }
        fnKey.onChange = { [weak self] held in self?.content.setFnHeld(held) }
        mirror.onFrame = { [weak self] surface in self?.mirrorBar.show(surface) }
        mirrorBar.onSwitch = { [weak self] in self?.content.selectFirstGroup() }
        mirrorBar.onOpenScreenRecording = { [weak self] in self?.openScreenRecordingSettings() }
        mirrorBar.picture.onTouch = { [weak self] type, point, size in
            self?.mirror.touch(type, viewPoint: point, viewSize: size)
        }
    }

    private func startTimers() {
        timers = [
            RepeatingTimer(interval: 0.2) { [weak self] in self?.tickReservation() },
            RepeatingTimer(interval: 0.2) { [weak self] in self?.content.returnTick() },
            RepeatingTimer(interval: 0.5) { [weak self] in self?.nudgeWindows() },
            RepeatingTimer(interval: 0.5) { [weak self] in self?.content.refreshControls() },
            RepeatingTimer(interval: 0.5) { [weak self] in self?.refreshFullScreen() }
        ]
    }

    private func observeSystemEvents() {
        let center = NotificationCenter.default
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let screens = center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // A display change (the lid, a mirror, an external display) re-runs the bar's display choice at once.
            self?.tickReservation()
            self?.refreshFullScreen()
        }
        let launches = workspaceCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.tickReservation()
        }
        let spaces = workspaceCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refreshFullScreen()
        }
        let activations = workspaceCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refreshFullScreen()
        }
        observers = [
            (center, screens),
            (workspaceCenter, launches),
            (workspaceCenter, spaces),
            (workspaceCenter, activations)
        ]
        observers += observeBarReturnEvents()
        observers += observeSessionResumeEvents()
        observers += observeAppCommandApps()
        observers += observeNudgerAppQuits()
    }

    /// The observers that bring the app command buttons up to date when an app launches or quits. Each one reads the
    /// apps again and redraws the bar's controls, so a button wakes or dims as its app launches or quits.
    private func observeAppCommandApps() -> [(center: NotificationCenter, token: NSObjectProtocol)] {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let launches = workspaceCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refreshAppCommandButtons()
        }
        let quits = workspaceCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refreshAppCommandButtons()
        }
        return [(workspaceCenter, launches), (workspaceCenter, quits)]
    }

    /// Reads each app again and redraws the bar's controls, so every app command button shows each app's state now.
    private func refreshAppCommandButtons() {
        dispatcher.appCommands.readApps()
        content.refreshControls()
    }

    /// The observers that send a temporary view of the bar back to the main view: the Mac is about to
    /// sleep, the screens have slept, the session has resigned (a lock, a fast user switch, a login
    /// window), or the screen has locked. Each of them calls `endTemporaryView()` on the bar's content,
    /// so no countdown is left to run behind a bar the user cannot see. They also stop the mini screen: a sleep
    /// suspends it, and a resign or a lock locks it. `observeSessionResumeEvents()` starts it again. The tokens
    /// are returned with the center that issued them, so shutdown removes them.
    private func observeBarReturnEvents() -> [(center: NotificationCenter, token: NSObjectProtocol)] {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let sleep = workspaceCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.content.endTemporaryView()
            self?.miniScreenPause.suspend()
        }
        let screensSleep = workspaceCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.content.endTemporaryView()
            self?.miniScreenPause.suspend()
        }
        let resigned = workspaceCenter.addObserver(
            forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.content.endTemporaryView()
            self?.miniScreenPause.lock()
        }
        // A screen lock is announced on the distributed notification center, so it needs its own center.
        let distributedCenter: NotificationCenter = DistributedNotificationCenter.default()
        let screenLocked = distributedCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main
        ) { [weak self] _ in
            self?.content.endTemporaryView()
            self?.miniScreenPause.lock()
        }
        return [
            (workspaceCenter, sleep),
            (workspaceCenter, screensSleep),
            (workspaceCenter, resigned),
            (distributedCenter, screenLocked)
        ]
    }

    /// The observers that start the mini screen again after the Mac wakes, the screens wake, the session becomes
    /// active, or the screen unlocks. A wake calls `resume()`, which starts the mini screen only when a sleep, a resign
    /// or a lock stopped it, and not while the screen is locked. An unlock or an active session calls `unlock()`,
    /// which clears the lock and then does the same. The tokens are returned with the center that issued them, so
    /// shutdown removes them.
    private func observeSessionResumeEvents() -> [(center: NotificationCenter, token: NSObjectProtocol)] {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let wake = workspaceCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.miniScreenPause.resume()
        }
        let screensWake = workspaceCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.miniScreenPause.resume()
        }
        let becameActive = workspaceCenter.addObserver(
            forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.miniScreenPause.unlock()
        }
        // The unlock is announced on the distributed notification center, as the lock is.
        let distributedCenter: NotificationCenter = DistributedNotificationCenter.default()
        let screenUnlocked = distributedCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main
        ) { [weak self] _ in
            self?.miniScreenPause.unlock()
        }
        return [
            (workspaceCenter, wake),
            (workspaceCenter, screensWake),
            (workspaceCenter, becameActive),
            (distributedCenter, screenUnlocked)
        ]
    }

    /// Chooses the bar's display and its scale, applies the reservation, then moves the bar to its row on that display.
    /// The content is built again when the row or the scale changes. With no bar display the bar keeps its last row and
    /// scale, and the reservation is released. Does nothing after shutdown, so a notification that arrives late cannot
    /// apply the row again.
    private func tickReservation() {
        guard !isShutDown else { return }
        barDisplay = ActiveDisplayReader.barDisplay()
        let previousFactor = barScale.factor
        // TEMP-SCALE: the test value caps the scale here, as the bar's display width sets it.
        barScale = BarScale.choose(
            displayWidth: barDisplay?.frame.width, testValue: testScale, keeping: barScale)
        // The reserved row is the bar's real height, so it follows the scale the bar is drawn at.
        reservation.tick(barDisplay: barDisplay, barHeight: barScale.realHeight(natural: barHeight))
        guard let display = barDisplay else {
            reportBarToMiniScreen()
            return
        }
        let row = BarGeometry.row(
            applied: reservation.record,
            screen: display.frame,
            bottomInset: DockEnvironmentReader.bottomInset(on: display),
            barHeight: barScale.realHeight(natural: barHeight))
        currentRow = row
        reportBarToMiniScreen()
        guard panel.place(row: row, scale: barScale) else { return }
        // The layout works at the design size: the real row over the scale, and the bar's height over the scale.
        let designWidth = barScale.virtualWidth(real: row.width)
        content.barWidth = designWidth
        content.barHeight = barScale.virtualHeight(natural: barHeight)
        content.barScale = barScale
        edit.barWidthChanged(designWidth)
        // The tab marks the rows the bar drops at the same width, so it hears of the new row too.
        functions.barWidthChanged(designWidth)
        if edit.isEditing {
            // This runs while the bar is hidden too: `place` moves the hidden popup and never shows the tab strip.
            popup.place(row: row, display: display.frame, scale: barScale)
        }
        // A new scale draws the bar at another size, so a tooltip over the old size is hidden here.
        // A changed row or a new scale rebuilds the bar below. The rebuild closes the group picker, and
        // the old buttons hide the tooltip as they leave the window. With neither changed, the guard
        // above returns early, so the picker and the tooltip stay as they were.
        if barScale.factor != previousFactor {
            BarTooltip.shared.hide()
        }
        content.rebuildBar()
    }

    private func nudgeWindows() {
        guard NudgerPreference.isEnabled, !barHidden, let display = barDisplay else { return }
        nudge.tick(bar: currentRow, screen: display.frame)
    }

    /// Hides the bar while a full screen window covers the bar's display, and while there is no bar display (the lid is
    /// closed, or the built-in display is mirrored). It shows the bar again when neither holds. The focused window's full
    /// screen flag counts with the Accessibility grant, and only while that window is on the bar's display. The flag is read
    /// only when geometry does not decide. An unreadable flag keeps the last readable one for one tick. It runs at launch,
    /// on a space change, on an app activation, on a display change and every 0.5 s. The panel changes only when the answer
    /// does. Hiding keeps an open Edit Bar draft unsaved and edit mode on: a drag or a resize in progress is cancelled,
    /// and the popup and the tab strip hide with the bar. Showing brings the popup back with the bar and without taking
    /// the keyboard. The Functions tab's draft is untouched by either, since a closed lid and a mirrored display arrive
    /// here alike.
    private func refreshFullScreen() {
        guard !isShutDown else { return }
        // A missing bar display counts as covered, so the state hides the bar with it (see BarHiddenRule).
        let covered = BarHiddenRule.isHidden(
            barDisplay: barDisplay, fullScreenCovered: barDisplay.map { fullScreenCovers($0) } ?? false)
        switch fullScreen.update(covered: covered) {
        case .show?: barShown()
        case .hide?: barHid()
        case nil: break
        }
        reportBarToMiniScreen()
    }

    /// The bar is hidden, so nothing is saved and edit mode stays on with its draft. A drag or a resize in progress is
    /// cancelled, since its place was measured on a bar the user cannot see, and the bar is then redrawn from the draft
    /// that stays open, so the popup shows that draft as it is now. The popup and its tab strip hide with the bar. A
    /// temporary view goes back to the main view now and not behind the panel, unless an open edit holds that return.
    private func barHid() {
        edit.cancelDrag()
        if edit.isEditing {
            editChanged()
            // The popup is built only for an edit, so hiding it here never builds it.
            popup.hide()
        }
        // The bar is going away: a temporary view goes back to the main view now, not behind the panel. An open edit
        // holds that return while the user works in the popup, so only a bar with no edit open ends it here.
        if !edit.isEditing {
            content.endTemporaryView()
        }
        panel.hide()
    }

    /// The bar is back. The panel shows first, so that the popup can come in front of the bar on the bar's own row. An
    /// open edit brings its popup back with the bar, and the popup does not take the keyboard: the bar coming back is
    /// not the user asking for the popup, so the keyboard stays where it was. `barHidden` reads false here, since
    /// `refreshFullScreen` stored the new state before it called this.
    private func barShown() {
        panel.show()
        guard EditPopupVisibility.isVisible(isEditing: edit.isEditing, barHidden: barHidden) else { return }
        guard let model = edit.popupModel, let display = barDisplay else { return }
        popup.show(model: model, row: currentRow, display: display.frame, scale: barScale, takesKey: false)
    }

    /// True when a full screen window covers `display`: its geometry, the menu bar's own window, or the focused window's flag.
    private func fullScreenCovers(_ display: ActiveDisplay) -> Bool {
        let frame = display.frame
        let windows = WindowListReader.onScreenWindows()
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return FullScreenDecision.isCovered(
            geometryCovers: FullScreenRule.coversDisplay(frame, windows: windows, ownPID: ownPID),
            belowMenuBarCovers: FullScreenRule.coversBelowMenuBar(frame, windows: windows, ownPID: ownPID),
            axFullScreen: flagCarry.resolve(accessor.focusedWindowFullScreenFlag(onDisplay: frame)),
            accessibilityGranted: AccessibilityPermission.isTrusted)
    }

    /// A change of the draft. The bar's views follow the draft in place, so a drag keeps its views, and the popup shows
    /// the new state.
    private func editChanged() {
        guard let model = edit.popupModel else { return }
        content.repositionToDraft()
        popup.update(model)
    }

    /// Edit mode ended. The bar takes over the config the edit left, hides the popup, and shows the group the popup had
    /// open, also while fn is held. `fileWritten` tells whether the edit wrote the config file. The tab is told
    /// last, so it takes the file back once the bar has taken the config over.
    private func editEnded(layer: GroupID, layout: ConfigDocument, fileWritten: Bool) {
        config.adopt(layout, fileWritten: fileWritten)
        popup.hide()
        content.editEnded(on: layer)
        functions.editBarEnded()
    }

    /// The Functions tab wrote the config file, so the bar shows what the tab saved with no relaunch needed.
    /// The owner told the config service of that write already, so what is left is to clear what a written
    /// file clears and to draw the bar from the config that is there now. The settings path also brings the
    /// auto-return clock and the pin in step, which a saved shown or pinned group needs.
    private func functionsSaved() {
        config.adopt(config.owner.document, fileWritten: true)
        content.settingsChanged()
    }

    private func snapshot() -> StatusSnapshot {
        let fileProblem = edit.fileProblem
        let mayStart = EditStartRule.canStart(
            fileProblem: fileProblem, isEditing: edit.isEditing, fullScreenCovered: barHidden)
        return StatusSnapshot(
            groups: config.config.groups,
            selectedGroup: content.selectedGroup,
            appViewPreset: content.appViewPreset,
            nudgerOn: NudgerPreference.isEnabled,
            miniScreenOn: miniScreenOn,
            accessibilityGranted: AccessibilityPermission.isTrusted,
            screenRecordingGranted: ScreenRecordingPermission.isGranted,
            configProblem: config.message ?? fileProblem,
            missingSwitchTargets: SwitchTargets.missingMessages(
                in: content.shownItems, groups: config.config.groups),
            configNote: config.note,
            configWarnings: config.warnings.map(\.message),
            droppedItems: content.droppedCount,
            problems: problems(),
            editing: edit.isEditing,
            // The tab holds the file while its draft has changes, so Edit Bar is refused then, and the tab's
            // reason comes first, since it explains that disabled menu item, and the menu adds the "Edit: "
            // prefix. The older Edit Bar note shows when the tab has no changes left.
            canEdit: mayStart && functions.allowsEditBar,
            editNotice: functions.editBarNotice ?? edit.notice,
            updateFound: updates.updateFound)
    }

    /// Every problem to list in the menu, one line each.
    private func problems() -> [String] {
        [
            reservation.problem,
            mirror.problem,
            dispatcher.problem,
            settings.problem,
            nudge.problem
        ].compactMap { $0 }
    }

    /// The observer that forgets the window nudger's records of an app when the app quits, so that no record is kept
    /// for an app that is gone. It runs on the main queue, where the nudger is used.
    private func observeNudgerAppQuits() -> [(center: NotificationCenter, token: NSObjectProtocol)] {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let quits = workspaceCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let running = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let running else { return }
            self?.nudge.forgetApp(processID: running.processIdentifier)
        }
        return [(workspaceCenter, quits)]
    }
}

extension AppCoordinator: StatusMenuActions {
    /// Shows the group `id`. While editing, the controller refuses the choice, so the group changes only in
    /// the edit popup. The app view is on the bar while an app with a preset is in front, or while a group of the
    /// file holds its id, since that group hides the app view. A choice of the app view when neither holds does
    /// nothing, as a switch to it does (`BarContentController.switchToGroup`).
    func selectGroup(_ id: GroupID) {
        guard id != GroupID.appView || content.lists(id) else { return }
        content.select(id)
    }

    /// Starts edit mode on the group the bar shows.
    /// The selected group is not changed by starting, so the group the user chose is still there after editing.
    /// A draft of the tab that is not saved yet refuses the start, since the two never edit config.json at
    /// once. Such a start leaves the edit off and says nothing, since the menu showed the reason already.
    func startEditing() {
        let fileProblem = edit.fileProblem
        // A hidden bar, covered by a full screen window or with no display, cannot be edited.
        let mayStart = EditStartRule.canStart(
            fileProblem: fileProblem, isEditing: edit.isEditing, fullScreenCovered: barHidden)
        guard mayStart, functions.allowsEditBar else {
            edit.refuseStart(fileProblem: fileProblem)
            return
        }
        // The view on screen and the app in front decide what Edit Bar opens. The controller reads the entry from the
        // config the edit starts on, so the entry and the session come from one document.
        // An app view in front as the edit starts makes the session reserve the group switch and the pin for the edit.
        let situation = AppEditStart(
            onScreen: content.visibleView, preset: content.appViewPreset,
            reservesAppSwitch: content.appViewPreset != nil)
        guard
            edit.start(
                from: situation, inMemory: config.config, barWidth: content.barWidth,
                frontBundleID: frontApp.bundleID)
        else { return }
        // The tab's lock takes the news that the bar holds the file now, so its lists go read-only and its
        // draft is dropped.
        functions.editBarStarted()
        mirror.leave()
        // The open edit holds the return of a temporary view while the user works in the popup.
        content.setEditing(true)
        content.rebuildBar()
        if let model = edit.popupModel, let display = barDisplay {
            popup.show(model: model, row: currentRow, display: display.frame, scale: barScale)
        }
    }

    /// The status menu's Save item: saves the draft and ends edit mode, also while the bar is hidden. A failed save
    /// keeps edit mode open and shows its reason in the menu.
    func finishEditing() {
        edit.done()
    }

    /// Shows the Settings window: the same window every time, on the tab it showed last.
    func openSettings() {
        settingsWindow.show()
    }

    func toggleNudger() {
        NudgerPreference.isEnabled.toggle()
    }

    func openConfigFolder() {
        _ = try? FileManager.default.createDirectory(
            at: AppSupportPaths.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(AppSupportPaths.folder)
    }

    func openAccessibilitySettings() {
        AccessibilityPermission.requestWithPrompt()
        NSWorkspace.shared.open(AccessibilityPermission.settingsURL)
    }

    func openScreenRecordingSettings() {
        ScreenRecordingPermission.request()
        NSWorkspace.shared.open(ScreenRecordingPermission.settingsURL)
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }

    /// Checks for updates, for the found update that the status menu offers. The updater brings its window forward.
    func checkForUpdates() {
        updates.checkForUpdates()
    }
}

/// What the Appearance tab takes from the app: the look the bar shows, why the config file cannot be used,
/// and the way to apply a look. Everything goes through here, so the tab never touches the config owner.
extension AppCoordinator: AppearanceSettingsHost {
    /// The look the bar shows now: the appearance the config owner holds, which is what the bar draws from.
    var appliedAppearance: Appearance {
        config.owner.document.appearance
    }

    /// The plain reason the config file cannot be used now, or nil when it can be. The file is read each time
    /// it is asked, so the reason is the one now and not the one at launch. The reason the launch flow kept
    /// comes first, since it is why the run started without the file.
    var fileProblem: String? {
        config.message ?? edit.fileProblem
    }

    /// Writes `appearance` through the config owner and, when the bar takes it, draws the bar on it again.
    /// The report says whether the bar took the look and the line to show under the buttons.
    func applyAppearance(_ appearance: Appearance) -> AppearanceApplyReport {
        let outcome = config.owner.update { $0.appearance = appearance }
        let report = AppearanceApplyReport(outcome: outcome)
        if report.looksApplied {
            appearanceChanged()
        }
        return report
    }
}

/// What the Bar block of the General tab takes from the app: the Default Group, the Secondary Group, the apps with their
/// own choice and the return settings the bar runs with, and the ways to set them. The bar follows the running config,
/// so each setting is read from it and set through the config service, which takes a change into the run when the
/// owner took it.
extension AppCoordinator: BarSettingsHost {
    /// The seconds the running config holds for a temporary view to wait. "Never" keeps them when it is chosen.
    var returnSeconds: Int {
        config.config.returnSeconds
    }

    /// What the Bar block shows, read from the running config: its groups, its Default Group, its Secondary Group and its
    /// return settings.
    func barSettings(keptChoice: ReturnClickChoice) -> BarSettingsModel {
        BarSettingsModel(document: config.config, keptChoice: keptChoice)
    }

    /// The apps with their own choice, read from the running config. Their names and icons come from the apps that are
    /// installed now, and Touchbara's own entry is no row.
    func appChoices() -> AppChoicesModel {
        AppChoicesModel(
            document: config.config, ownBundleID: Bundle.main.bundleIdentifier,
            installedApp: AppCoordinator.installedApp(bundleID:))
    }

    /// The name and the icon path of the app `bundleID` when it is installed, or nil when it is not. The name is the one
    /// Finder shows for the app's bundle.
    static func installedApp(bundleID: String) -> InstalledApp? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        return InstalledApp(name: FileManager.default.displayName(atPath: url.path), iconPath: url.path)
    }

    /// Chooses the Default Group, App Group or one group, and draws the bar on it.
    func chooseDefaultGroup(_ choice: DefaultGroupChoice) {
        ConfigService.logSettingsChange(config.chooseDefaultGroup(choice), "Default Group setting")
        content.settingsChanged()
    }

    /// Sets the Secondary Group, the main view of the whole bar under App Group, to the group `id`, and draws the bar on
    /// it. The bar pin never sets it: it pins the view for the app in front.
    func setMainView(_ id: GroupID) {
        ConfigService.logSettingsChange(config.setMainView(id), "Secondary Group setting")
        content.settingsChanged()
    }

    /// Saves the held changes of the apps list in one write, logs what came of it when the owner did not write it, and
    /// draws the bar on the result. A refused save leaves the changes held in the list.
    func saveAppChoices(_ changes: [AppChoiceChange]) -> ConfigUpdateOutcome {
        let outcome = config.saveAppChoices(changes)
        ConfigService.logSettingsChange(outcome, "apps list")
        content.settingsChanged()
        return outcome
    }

    /// Sets the return settings, the seconds and the clicks of `policy`, and the bar takes them at once.
    func setReturn(_ policy: ReturnPolicy) {
        ConfigService.logSettingsChange(config.setReturn(policy), "return setting")
        content.settingsChanged()
    }

    /// Sets what holding fn shows, one group of the bar or the next group, and draws the bar on it.
    func setFnHold(_ choice: FnHoldChoice) {
        ConfigService.logSettingsChange(config.setFnHold(choice), "holding fn setting")
        content.settingsChanged()
    }

    /// Calls `handler` after every change of the running config, so the Bar block reads it again.
    func observeBarChanges(_ handler: @escaping () -> Void) {
        config.observeChanges(handler)
    }
}
