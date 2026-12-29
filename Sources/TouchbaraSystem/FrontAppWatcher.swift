import AppKit
import TouchbaraCore

/// Feeds a `FrontAppTracker` from the workspace notifications and tells `onChange` whenever the tracked app
/// changes, so that the bar shows the buttons of the app that is in front now.
///
/// Main thread only: the observers are added with no queue, so each of them runs at once on the thread that posts
/// the notification, which is the main thread for the workspace center, and every property is read and written
/// from there. Not actor isolated and not `Sendable`.
public final class FrontAppWatcher {
    /// Called with the bundle id of the app in front every time the tracked app changes, and with nil once the
    /// tracking was cleared. It is never called for the first read of a `start()`, since the caller reads
    /// `bundleID` right after `start()` and no change has happened yet.
    public var onChange: ((String?) -> Void)?
    /// The bundle id of the app whose buttons show, or nil while no app is tracked.
    public var bundleID: String? { tracker.bundleID }
    private let center: NotificationCenter
    /// Reads the app in front now, or nil when the system names none.
    private let frontmost: () -> FrontApp?
    /// Reads the app one notification is about, or nil when the notification names none.
    private let app: (Notification) -> FrontApp?
    /// The process the tracker is built for, Touchbara's own.
    private let ownProcessID: Int32
    private var tracker: FrontAppTracker
    /// The observers this watcher holds, so that `stop()` and a second `start()` can remove every one of them.
    private var tokens: [NSObjectProtocol] = []

    /// Built for the real workspace: its shared notification center, this process, the app the system reports in
    /// front now, and the app one notification is about.
    public convenience init() {
        self.init(
            center: NSWorkspace.shared.notificationCenter,
            ownProcessID: ProcessInfo.processInfo.processIdentifier,
            frontmost: { NSWorkspace.shared.frontmostApplication.map(frontApp(from:)) },
            app: { reportedApp($0) })
    }

    /// Built with both system reads injected, so a test can watch a private center with the apps it chooses.
    /// `frontmost` answers the app in front now, and `app` answers the app one notification is about.
    public init(
        center: NotificationCenter,
        ownProcessID: Int32,
        frontmost: @escaping () -> FrontApp?,
        app: @escaping (Notification) -> FrontApp?
    ) {
        self.center = center
        self.ownProcessID = ownProcessID
        self.frontmost = frontmost
        self.app = app
        tracker = FrontAppTracker(ownProcessID: ownProcessID)
    }

    /// The app in front right now, read from the system and filtered by nothing: Touchbara's own process, an accessory
    /// app and no app in front are all reported as they are. It needs no `start()`. The press guard reads it, since a
    /// typed text needs the process of the app in front and not only its bundle id.
    public func frontmostApp() -> FrontApp? {
        frontmost()
    }

    /// The bundle id of the app in front right now, read from the system and filtered by nothing: Touchbara's own
    /// process, an accessory app and no app in front are all reported as they are. It needs no `start()`.
    public func frontmostBundleID() -> String? {
        frontmostApp()?.bundleID
    }

    /// Begins the watching. The observers already held are removed first, so a second `start()` never observes
    /// twice, the tracking begins from a fresh tracker, and the app in front is then read once. That first read
    /// reports nothing, since the caller reads `bundleID` right after `start()`.
    public func start() {
        removeObservers()
        tracker = FrontAppTracker(ownProcessID: ownProcessID)
        let activations = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: nil
        ) { [weak self] notification in
            self?.activated(notification)
        }
        let terminations = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: nil
        ) { [weak self] notification in
            self?.terminated(notification)
        }
        tokens = [activations, terminations]
        if let reported = frontmost() {
            _ = tracker.activated(reported)
        }
    }

    /// Ends the watching: the observers are removed, so nothing is tracked or reported after this. What was
    /// tracked stays, so the bar keeps showing what it showed when the watching ended, and a `start()` after a
    /// `stop()` works again.
    public func stop() {
        removeObservers()
    }

    /// Removes the observers this watcher holds and empties the list, so that no notification is ever handled
    /// twice and a watcher nothing holds any more stops hearing the workspace.
    private func removeObservers() {
        for token in tokens {
            center.removeObserver(token)
        }
        tokens = []
    }

    /// Feeds one activation notification to the tracker and tells `onChange` when the tracked app changed. A
    /// notification that names no app says nothing about any app, so it is ignored.
    private func activated(_ notification: Notification) {
        guard let reported = app(notification) else { return }
        guard tracker.activated(reported) else { return }
        onChange?(tracker.bundleID)
    }

    /// Feeds one termination notification to the tracker and tells `onChange` when the tracked app changed. A
    /// notification that names no app says nothing about any app, so it is ignored.
    private func terminated(_ notification: Notification) {
        guard let reported = app(notification) else { return }
        guard tracker.terminated(reported) else { return }
        onChange?(tracker.bundleID)
    }

    deinit {
        removeObservers()
    }
}

/// The app one workspace notification is about, or nil when the notification names none: the workspace says which
/// app it activated or terminated in its `userInfo`, and one without it is about no app.
private func reportedApp(_ notification: Notification) -> FrontApp? {
    let running = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    return running.map(frontApp(from:))
}

/// The facts about one running application that the tracker needs: what it is called, which process it runs in,
/// and whether it is an app of its own rather than an accessory app such as Spotlight or Raycast.
private func frontApp(from running: NSRunningApplication) -> FrontApp {
    FrontApp(
        bundleID: running.bundleIdentifier,
        processID: running.processIdentifier,
        isRegular: running.activationPolicy == .regular)
}
