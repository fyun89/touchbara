import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The application delegate. It runs the launch questions about an old-format config file before anything
/// else is built, starts the coordinator when the run may start, answers whether the app may terminate now,
/// and lets the coordinator restore the Dock and the Touch Bar when the app terminates.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: AppCoordinator?
    /// Kept for the life of the app: Sparkle holds its delegates weakly, so nothing else would keep the updater alive.
    private var updates: UpdateController?

    /// Starts the updater first, so a crash later in launch still leaves a chance to update. Then it runs the launch
    /// flow, and builds the app only when the run may start. A Quit answers before the coordinator exists.
    func applicationDidFinishLaunching(_ notification: Notification) {
        let updater = UpdateController()
        updates = updater
        updater.start()
        let outcome = ConfigStartupFlow.run(
            store: ConfigStore(fileURL: AppSupportPaths.configFile), asker: AlertStartupAsker())
        switch outcome {
        case .quit:
            NSApp.terminate(nil)
            return
        case .started(let startup):
            let service = ConfigService(startup: startup)
            let notifier = ConfigNotifier(fileName: AppSupportPaths.configFile.lastPathComponent)
            notifier.raiseLaunchNotices(startup)
            let started = AppCoordinator(config: service, notifier: notifier, updates: updater)
            coordinator = started
            started.start()
        }
    }

    /// The answer to a terminate request: with a coordinator the quit controller decides, asking about the
    /// open drafts and the unapplied look; without one there is nothing to ask, so the app ends at once. The
    /// launch flow's Quit and a quit before the coordinator exists land here too, and must not wait.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let coordinator else { return .terminateNow }
        return coordinator.terminationReply()
    }

    /// Restores the Dock and the Touch Bar once the app has decided to terminate. It does nothing when the
    /// app quit at the launch flow, so the coordinator stays optional.
    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.shutdown()
    }
}
