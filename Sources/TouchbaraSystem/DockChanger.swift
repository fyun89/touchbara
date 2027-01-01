import AppKit
import Foundation
import TouchbaraCore
import os

/// What the Dock change needs from the Dock: its two settings, its process, and its restart. The app uses
/// `SystemDockSettings`; tests pass fakes.
public protocol DockSettingsWriting {
    /// Sets `autohide` to true and `orientation` to bottom in the Dock's preferences. Throws when they are not saved,
    /// and a write that throws leaves `read()` as it was.
    func write() throws
    /// Restarts the Dock so that it reads the saved settings. Throws when the restart fails.
    func restartDock() throws
    /// The Dock's two settings as they are now.
    func read() -> DockPreferences
    /// True while a Dock process is running.
    func dockRunning() -> Bool
}

/// Why a Dock change failed. The reason goes to the log; the user sees only the failure alert.
enum DockChangeError: Error {
    case preferencesNotSaved
    case dockNotRestarted(status: Int32)
}

/// The preference calls `SystemDockSettings` makes on the Dock's domain. The app uses `CFDockPreferenceStore`; tests
/// pass a fake, so no test touches the real Dock's preferences.
protocol DockPreferenceStore {
    /// The value this process reads for `key`, or nil when it is unset.
    func value(forKey key: String) -> CFPropertyList?
    /// Sets `key` in this process's preferences, or removes it when `value` is nil. This process reads the new value
    /// at once, before `synchronize` saves it.
    func setValue(_ value: CFPropertyList?, forKey key: String)
    /// Saves this process's changes to the domain. False when they could not be saved.
    func synchronize() -> Bool
}

/// This process's preferences for one domain, through the CoreFoundation calls that `DockPreferences.current()` makes.
struct CFDockPreferenceStore: DockPreferenceStore {
    private let domain: CFString

    init(domain: String) {
        self.domain = domain as CFString
    }

    func value(forKey key: String) -> CFPropertyList? {
        CFPreferencesCopyAppValue(key as CFString, domain)
    }

    func setValue(_ value: CFPropertyList?, forKey key: String) {
        CFPreferencesSetAppValue(key as CFString, value, domain)
    }

    func synchronize() -> Bool {
        CFPreferencesAppSynchronize(domain)
    }
}

/// The Dock of this Mac: its preferences in the `com.apple.dock` domain, and its process. The domain name is also the
/// Dock's bundle identifier.
public struct SystemDockSettings: DockSettingsWriting {
    private static let dockDomain = "com.apple.dock"
    private static let autohideKey = "autohide"
    private static let orientationKey = "orientation"

    private let store: any DockPreferenceStore

    public init() {
        store = CFDockPreferenceStore(domain: Self.dockDomain)
    }

    init(store: any DockPreferenceStore) {
        self.store = store
    }

    public func write() throws {
        let previousAutohide = store.value(forKey: Self.autohideKey)
        let previousOrientation = store.value(forKey: Self.orientationKey)
        store.setValue(kCFBooleanTrue, forKey: Self.autohideKey)
        store.setValue("bottom" as CFString, forKey: Self.orientationKey)
        guard store.synchronize() else {
            // The save failed, but this process may still read the new values. Put the old ones back, so every
            // reader here sees the Dock as it was, and a retry starts from the true state.
            store.setValue(previousAutohide, forKey: Self.autohideKey)
            store.setValue(previousOrientation, forKey: Self.orientationKey)
            throw DockChangeError.preferencesNotSaved
        }
    }

    public func restartDock() throws {
        let killall = Process()
        killall.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        killall.arguments = ["Dock"]
        try killall.run()
        killall.waitUntilExit()
        guard killall.terminationStatus == 0 else {
            throw DockChangeError.dockNotRestarted(status: killall.terminationStatus)
        }
    }

    public func read() -> DockPreferences {
        let orientation = store.value(forKey: Self.orientationKey) as? String
        let autohide = store.value(forKey: Self.autohideKey) as? Bool
        return DockPreferences(edge: DockPreferences.edge(named: orientation), autohide: autohide ?? false)
    }

    public func dockRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: Self.dockDomain).isEmpty
    }
}

/// Changes the Dock to hidden at the bottom and reports whether the change took. Main thread only: the app calls it
/// from the main run loop, and its read-back runs on the scheduler it is given.
public final class DockChanger {
    /// The time between two read-backs, in seconds.
    static let pollInterval: TimeInterval = 0.25
    /// How long the Dock may take to run again with both settings, counted from the restart, in seconds.
    static let readBackLimit: TimeInterval = 5

    private static let logger = Logger(subsystem: "dev.touchbara.app", category: "dock")

    private let dock: any DockSettingsWriting
    private let scheduler: any DelayScheduling
    private let clock: any MiniScreenClock
    /// The clock time of the restart. The read-back limit is counted from it.
    private var restartedAt: TimeInterval = 0

    /// True from the start of a change until its completion has been called.
    public private(set) var isWorking = false

    public init(dock: any DockSettingsWriting, scheduler: any DelayScheduling, clock: any MiniScreenClock) {
        self.dock = dock
        self.scheduler = scheduler
        self.clock = clock
    }

    /// Changes the Dock and calls `completion` with whether the change took. A Dock that is already hidden at the
    /// bottom reports true at once, with no write. A call made while a change is working does nothing.
    public func change(completion: @escaping (Bool) -> Void) {
        start(writeEvenIfSet: false, completion: completion)
    }

    /// Tries the change again after one that did not take. Unlike `change`, it writes and restarts the Dock even when
    /// its settings already read as set: a restart that failed after the save leaves the settings set while the Dock
    /// still runs the old ones, so the retry must restart the Dock rather than report it as set. A call made while a
    /// change is working does nothing.
    public func retry(completion: @escaping (Bool) -> Void) {
        start(writeEvenIfSet: true, completion: completion)
    }

    /// The change that `change` and `retry` start. Unless `writeEvenIfSet` is true, a Dock that already reads as set
    /// reports true at once, with no write and no restart.
    private func start(writeEvenIfSet: Bool, completion: @escaping (Bool) -> Void) {
        guard !isWorking else { return }
        guard writeEvenIfSet || !isSetNow() else {
            completion(true)
            return
        }
        isWorking = true
        do {
            try dock.write()
            try dock.restartDock()
        } catch {
            Self.logger.error("The Dock change failed: \(String(describing: error), privacy: .public)")
            finish(false, completion)
            return
        }
        restartedAt = clock.now()
        scheduler.runAfter(Self.pollInterval) { self.readBack(completion) }
    }

    /// Reads the Dock back: true and done once it runs with both settings. Otherwise it reads again after the poll
    /// interval, until the read-back limit has passed, and then reports false.
    private func readBack(_ completion: @escaping (Bool) -> Void) {
        if dock.dockRunning(), isSetNow() {
            finish(true, completion)
        } else if clock.now() - restartedAt >= Self.readBackLimit {
            logNotBack()
            finish(false, completion)
        } else {
            scheduler.runAfter(Self.pollInterval) { self.readBack(completion) }
        }
    }

    /// Whether the Dock is hidden at the bottom now, as its settings read at this moment. The Settings Dock row reads
    /// the Dock through this, so the row and the change see the same Dock.
    public func isSetNow() -> Bool {
        let settings = dock.read()
        return DockSetup.isSet(edge: settings.edge, autohide: settings.autohide)
    }

    private func logNotBack() {
        let settings = dock.read()
        let detail =
            "edge \(settings.edge.rawValue), autohide \(settings.autohide), running \(dock.dockRunning())"
        Self.logger.error("The Dock was not set within the read-back limit: \(detail, privacy: .public)")
    }

    private func finish(_ succeeded: Bool, _ completion: @escaping (Bool) -> Void) {
        isWorking = false
        completion(succeeded)
    }
}
