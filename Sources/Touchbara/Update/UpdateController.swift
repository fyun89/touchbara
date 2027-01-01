import AppKit
import Sparkle
import TouchbaraCore

/// The app's updater. A release build runs Sparkle's standard updater, started once at launch; a source build creates
/// no Sparkle object at all. Sparkle's delegate callbacks feed the session and the update banner. An update found by
/// the daily check appears in the status menu and opens no window by itself; its banner announces it once per version.
final class UpdateController: NSObject, UpdateControlling {
    let availability: UpdateAvailability
    /// Sparkle's standard updater, or nil in a source build. Kept here because Sparkle holds its delegates weakly.
    private var standard: SPUStandardUpdaterController?
    private var session = UpdateSession()
    private var canCheckObserver: NSKeyValueObservation?
    private var canCheckHandlers: [(Bool) -> Void] = []
    /// The banner for a found update. Kept here, since the notification centre holds its delegate weakly.
    private let banner: UpdateNotifier

    /// Decides what this build is from the feed address and the public key in the bundle's Info.plist, and takes the
    /// banner that announces a found update.
    init(bundle: Bundle = .main, banner: UpdateNotifier) {
        availability = UpdateAvailability.of(
            feedURL: bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String,
            publicKey: bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String)
        self.banner = banner
        super.init()
    }

    /// Starts the updater once, at launch. A source build starts nothing. A release build checks at once only when the
    /// daily check is on.
    func start() {
        guard availability == .release else { return }
        let created = SPUStandardUpdaterController(
            startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        standard = created
        let plan = UpdateStartPlan.of(
            availability: availability, automaticChecks: created.updater.automaticallyChecksForUpdates)
        // Sparkle reads a feed address stored under SUFeedURL in the defaults before the Info.plist one, so a stored
        // value could point a release build at any server. Clearing it first keeps the release feed in charge.
        created.updater.clearFeedURLFromUserDefaults()
        if plan.startsUpdater {
            created.startUpdater()
        }
        if plan.checksNow {
            created.updater.checkForUpdatesInBackground()
        }
    }

    var canCheck: Bool {
        standard?.updater.canCheckForUpdates ?? false
    }

    var automaticChecks: Bool {
        get { standard?.updater.automaticallyChecksForUpdates ?? false }
        set { standard?.updater.automaticallyChecksForUpdates = newValue }
    }

    var updateFound: Bool {
        session.updateFound
    }

    /// Checks for updates when Sparkle can, then brings the app forward so that its update window shows in front. The
    /// activation policy is never changed, so no Dock icon appears.
    func checkForUpdates() {
        guard let updater = standard?.updater, updater.canCheckForUpdates else { return }
        updater.checkForUpdates()
        NSApp.activate()
    }

    /// Calls the handler at once with the current value, and again on each change. Call it after `start()`, so that
    /// the updater exists to watch.
    func observeCanCheck(_ handler: @escaping (Bool) -> Void) {
        canCheckHandlers.append(handler)
        handler(canCheck)
        guard canCheckObserver == nil, let updater = standard?.updater else { return }
        canCheckObserver = updater.observe(\.canCheckForUpdates, options: [.new]) { [weak self] _, change in
            let value = change.newValue ?? false
            self?.canCheckHandlers.forEach { $0(value) }
        }
    }
}

extension UpdateController: SPUUpdaterDelegate {
    /// The test feed when the defaults key holds an accepted address, and nil otherwise, so that Sparkle reads the feed
    /// the build was made with.
    func feedURLString(for updater: SPUUpdater) -> String? {
        UpdateTestFeed.accepted(UserDefaults.standard.string(forKey: UpdateTestFeed.defaultsKey))
    }
}

extension UpdateController: SPUStandardUserDriverDelegate {
    /// True: gentle reminders are on, so a found update may be offered in the status menu without a window.
    var supportsGentleScheduledUpdateReminders: Bool {
        true
    }

    /// Always false: an update found by a scheduled check never opens a window by itself. The status menu offers it.
    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        false
    }

    /// The session shows the update, or offers it in the menu, so the update is held until the session finishes. The
    /// banner announces it too, unless the user started the check, since that check's window is already open.
    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        session.willShow()
        banner.announce(version: update.displayVersionString, userInitiated: state.userInitiated)
    }

    /// The user has given the update attention, by bringing its window forward, installing it or skipping it. The
    /// banner leaves Notification Center then.
    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        banner.removeBanner()
    }

    /// The session has finished, by a skip, a later reminder, an install or an error, so the menu stops offering it
    /// and the banner leaves Notification Center too.
    func standardUserDriverWillFinishUpdateSession() {
        session.didFinish()
        banner.removeBanner()
    }
}
