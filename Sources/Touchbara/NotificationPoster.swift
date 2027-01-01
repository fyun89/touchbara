import Foundation
import UserNotifications

/// The one place that posts a macOS notification and asks for the permission it needs, so that every notice follows
/// the same rule. A notice is posted only when notifications are allowed. When they are not yet answered, the
/// permission is asked once. When they are denied nothing is posted, and the menu stays the only signal. A process
/// that is not a bundle with an identifier (`swift run`) has no notification centre, so it posts nothing. Main thread
/// only.
final class NotificationPoster {
    /// True when this process is a bundle with an identifier, the only kind of process that has a notification centre.
    static var hasCentre: Bool {
        Bundle.main.bundleIdentifier != nil
    }

    /// Posts a notice with `identifier` when notifications are allowed. The identifier is the key: a notice with the
    /// same identifier replaces the one already in the centre.
    func post(identifier: String, title: String, body: String) {
        guard Self.hasCentre else { return }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                Self.add(identifier: identifier, title: title, body: body, to: center)
            case .notDetermined:
                center.requestAuthorization(options: [.alert]) { granted, _ in
                    if granted {
                        Self.add(identifier: identifier, title: title, body: body, to: center)
                    }
                }
            default:
                break
            }
        }
    }

    /// Removes the delivered notice with `identifier` from the centre, so that it no longer sits in Notification
    /// Center.
    func remove(identifier: String) {
        guard Self.hasCentre else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    /// Adds the notice to the centre with no trigger, so that it shows at once.
    private static func add(
        identifier: String, title: String, body: String, to center: UNUserNotificationCenter
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        center.add(request)
    }
}
