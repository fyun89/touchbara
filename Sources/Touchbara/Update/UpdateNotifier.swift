import Foundation
import TouchbaraCore
import UserNotifications

/// The update banner. A found update gets one banner per version, from a check the user did not start. The banner
/// leaves Notification Center once the update has its window or its session ends. A plain click on it opens the
/// update window, and it shows while the app is frontmost. The centre holds its delegate weakly, so the updater keeps
/// this object alive. Main thread only.
final class UpdateNotifier: NSObject, UNUserNotificationCenterDelegate {
    private let poster: NotificationPoster
    private let defaults: UserDefaults
    /// The updater that a click checks through. Weak: the updater holds this object, not the other way round.
    private weak var updates: UpdateControlling?
    /// Decides whether a click checks now or is kept until the updater can check. Pure: see UpdateClickGate.
    private var clickGate = UpdateClickGate()

    init(poster: NotificationPoster = NotificationPoster(), defaults: UserDefaults = .standard) {
        self.poster = poster
        self.defaults = defaults
        super.init()
    }

    /// Makes this object the centre's delegate. Call it before the updater starts, so that a click which launched
    /// the app is heard. A process without a bundle identifier has no centre, so nothing is set.
    func install() {
        guard NotificationPoster.hasCentre else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    /// Ties the banner to the updater. Call it after the updater starts, since the updater must exist to be watched:
    /// a click kept from before the updater could check then runs as soon as it can.
    func watch(_ updates: UpdateControlling) {
        self.updates = updates
        updates.observeCanCheck { [weak self] canCheck in
            self?.runKeptClick(canCheck: canCheck)
        }
    }

    /// Records the version as announced, from any check, and posts its banner when the rule gives one. A check the
    /// user started never posts one, since its update window is already open.
    func announce(version: String, userInitiated: Bool) {
        let announced = defaults.stringArray(forKey: UpdateNotice.defaultsKey) ?? []
        let sighting = UpdateNotice.sighting(of: version, announced: announced, userInitiated: userInitiated)
        defaults.set(sighting.announced, forKey: UpdateNotice.defaultsKey)
        guard sighting.postsBanner else { return }
        poster.post(
            identifier: UpdateNotice.identifier,
            title: UpdateWords.noticeTitle(version: version),
            body: UpdateWords.noticeBody)
    }

    /// Removes the banner from Notification Center.
    func removeBanner() {
        poster.remove(identifier: UpdateNotice.identifier)
    }

    /// Checks for updates when the updater can, and otherwise keeps the click until it can. A click heard before the
    /// updater is watched is kept too, since the updater is not known yet.
    private func openUpdate() {
        guard clickGate.click(canCheck: updates?.canCheck ?? false) else { return }
        updates?.checkForUpdates()
    }

    /// Runs a click kept from before the updater could check, once the updater can.
    private func runKeptClick(canCheck: Bool) {
        guard clickGate.canCheckChanged(to: canCheck) else { return }
        openUpdate()
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Shows the update banner as a banner and a list entry while the app is frontmost. Any other notice gets an
    /// empty set, the same as with no delegate, so a config notice stays hidden while the app is frontmost.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let shows = UpdateNotice.presentsWhileActive(identifier: notification.request.identifier)
        completionHandler(shows ? [.banner, .list] : [])
    }

    /// A plain click on the update banner opens the update, on the main thread. Any other response does nothing.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        defer { completionHandler() }
        let identifier = response.notification.request.identifier
        guard UpdateNotice.opensUpdate(identifier: identifier, action: response.actionIdentifier) else {
            return
        }
        DispatchQueue.main.async { [weak self] in
            self?.openUpdate()
        }
    }
}
