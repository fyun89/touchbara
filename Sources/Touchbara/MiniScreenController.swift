import AppKit
import CoreGraphics
import TouchbaraCore
import TouchbaraSystem

extension Notification.Name {
    /// Posted when a mini screen setting changes in Settings. The controller reloads the preferences and shows them.
    static let miniScreenSettingChanged = Notification.Name("dev.touchbara.miniScreenSettingChanged")
}

/// Runs the mini screen in the app. It builds the real collaborators (the window reads, the Accessibility raiser, the event
/// sink, the preference store, the refresh timer and the panel) into one coordinator, and drives it from the bar's
/// place, the app activation, the refresh timer and the settings notification. Main thread only.
final class MiniScreenController {
    private let coordinator: MiniScreenCoordinator
    /// The swipe session. It is stopped silently at a lock or a sleep, before the ordinary stop runs.
    private let swipes: MiniScreenSwipeSession
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    /// Builds the mini screen, not yet shown. `gate` is the Accessibility read gate that the focused-window accessor
    /// shares, so a raise and a window read never call an app that is already paused.
    init(gate: AccessibilityReadGate, defaults: UserDefaults = .standard) {
        let presenter = MiniScreenPresenter()
        let dot = MiniScreenDotPresenter()
        let windows = MiniScreenWindowList()
        let isTrusted: () -> Bool = { AccessibilityPermission.isTrusted }
        let sink = TrustGatedEventSink(isTrusted: isTrusted, next: CGEventSink())
        let raiser = MiniScreenWindowRaiser(
            windowing: SystemAccessibilityWindowing(), gate: gate, isTrusted: isTrusted)
        let session = MiniScreenSwipeSession(
            sink: sink, windows: windows, scheduler: MainQueueScheduling(), clock: SystemUptimeClock(),
            pointer: CGPointerReader())
        let router = MiniScreenGestureRouter(
            raiser: raiser, session: session, dot: dot, windows: windows, isTrusted: isTrusted,
            dotLead: MiniScreenTheme.dotLead, report: { Log.app.error("\($0, privacy: .public)") })
        let environment = MiniScreenEnvironment(
            windowReads: { WindowListReader.miniScreenReads() },
            regularApps: { MiniScreenController.regularApps() },
            frontmostPID: { NSWorkspace.shared.frontmostApplication?.processIdentifier },
            ownPID: getpid(),
            isTrusted: isTrusted,
            clickThroughNumbers: { MiniScreenController.clickThroughNumbers(dot: dot) },
            displayFrames: { ActiveDisplayReader.activeDisplays().map(\.frame) })
        let coordinator = MiniScreenCoordinator(
            store: UserDefaultsMiniScreenStore(defaults: defaults), presenter: presenter,
            timer: MiniScreenRefreshTimer(), router: router, windows: windows, environment: environment,
            gap: BarTheme.popupGap)
        presenter.onCommand = { [weak coordinator] command in coordinator?.handle(command) }
        presenter.onNewTouch = { [weak coordinator] in coordinator?.touchBegan() ?? false }
        presenter.onResizeEnded = { [weak coordinator] in coordinator?.gripEnded() }
        self.coordinator = coordinator
        swipes = session
    }

    /// Starts the mini screen: shows what the preferences say, and keeps it current until `stop()`.
    func start() {
        guard observers.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        let activation = workspace.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.coordinator.refresh()
        }
        let settings = NotificationCenter.default.addObserver(
            forName: .miniScreenSettingChanged, object: nil, queue: .main
        ) { [weak self] _ in
            self?.coordinator.settingsChanged()
        }
        observers = [(workspace, activation), (NotificationCenter.default, settings)]
        coordinator.start()
    }

    /// Stops the mini screen for a lock or a sleep. The session stops silently first, so the ordinary stop that follows
    /// finds nothing open to end: only the one end event of an open scroll or coast goes out. Then `stop()` removes the
    /// observers, stops the refresh and hides the panel. `start()` puts all of it back.
    func stopSilently() {
        do {
            try swipes.stopSilently()
        } catch {
            let message = "Stopping the swipe at a lock failed: \(error)"
            Log.app.error("\(message, privacy: .public)")
        }
        stop()
    }

    /// Stops the mini screen: the observers are removed, the refresh stops, touches are cancelled, and nothing is shown.
    func stop() {
        observers.forEach { $0.center.removeObserver($0.token) }
        observers = []
        coordinator.stop()
    }

    /// Reports the bar's place on the display, or nil when the bar is hidden.
    func setBar(_ bar: MiniScreenBar?) {
        coordinator.setBar(bar)
    }

    /// The processes of the apps that show a Dock icon, by process id, with their names.
    private static func regularApps() -> [pid_t: String] {
        NSWorkspace.shared.runningApplications.reduce(into: [:]) { apps, app in
            guard app.activationPolicy == .regular else { return }
            apps[app.processIdentifier] = app.localizedName ?? ""
        }
    }

    /// The window numbers that let touches through: the dot only. The panel is solid: it takes the touches over its
    /// frame, so it is not among them.
    private static func clickThroughNumbers(dot: MiniScreenDotPresenter) -> Set<CGWindowID> {
        Set([dot.windowNumber].compactMap { $0 })
    }
}

/// The coordinator's refresh timer, on a `RepeatingTimer`. Starting a new one replaces the old, and stopping frees it,
/// which invalidates it.
final class MiniScreenRefreshTimer: MiniScreenRefreshTiming {
    private var timer: RepeatingTimer?

    func start(every interval: TimeInterval, _ action: @escaping () -> Void) {
        timer = RepeatingTimer(interval: interval, action: action)
    }

    func stop() {
        timer = nil
    }
}
