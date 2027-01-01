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
    /// The one Dock change of the app, so that only one change runs at a time.
    private let dockChanger = DockChanger(
        dock: SystemDockSettings(), scheduler: MainQueueScheduling(), clock: SystemUptimeClock())
    /// The launch offer for the Dock setup.
    private lazy var dockPrompt = DockPrompt(changer: dockChanger, defaults: .standard)

    /// Starts the updater first, so a crash later in launch still leaves a chance to update. Then it runs the launch
    /// flow, and builds the app only when the run may start. A Quit answers before the coordinator exists.
    func applicationDidFinishLaunching(_ notification: Notification) {
        // The banner becomes the notification centre's delegate before the updater starts, so that a click which
        // launched the app is heard. The updater keeps the banner alive.
        let banner = UpdateNotifier()
        banner.install()
        let updater = UpdateController(banner: banner)
        updates = updater
        updater.start()
        banner.watch(updater)
        let asker = ConfigStartupAskRecorder(wrapping: AlertStartupAsker())
        let outcome = ConfigStartupFlow.run(
            store: ConfigStore(fileURL: AppSupportPaths.configFile), asker: asker)
        switch outcome {
        case .quit:
            NSApp.terminate(nil)
            return
        case .started(let startup):
            let service = ConfigService(startup: startup)
            let notifier = ConfigNotifier(fileName: AppSupportPaths.configFile.lastPathComponent)
            notifier.raiseLaunchNotices(startup)
            let started = AppCoordinator(
                config: service, notifier: notifier, updates: updater, dock: dockChanger,
                dockPrompt: dockPrompt)
            coordinator = started
            started.start()
            offerDockSetup(startupAsked: asker.askedAnyQuestion, coordinator: started)
        }
    }

    /// Offers the Dock setup on the next turn of the run loop, so the bar is on screen before the offer decides. The
    /// bar's hidden rule is read on that turn too, so no offer opens while a full screen app hides the bar.
    private func offerDockSetup(startupAsked: Bool, coordinator: AppCoordinator) {
        DispatchQueue.main.async { [weak self] in
            self?.dockPrompt.showIfNeeded(barOnScreen: { !coordinator.barHidden }, startupAsked: startupAsked)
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
