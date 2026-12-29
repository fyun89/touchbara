import Foundation
import TouchbaraCore
import UserNotifications

/// Posts the config notices as macOS notifications. Each problem is raised once per launch, through
/// ConfigNoticeLog, so a menu open never repeats it. A notice is posted only when notifications are allowed.
/// When they are denied, or not yet answered, the menu line stays the only signal. A process that is not a
/// bundle with an identifier (`swift run`) posts nothing, since the notification centre needs a bundle. Main
/// thread only.
final class ConfigNotifier {
    /// The last path component of the config file. A notice names this file name and never a folder path.
    private let fileName: String
    private var log = ConfigNoticeLog()

    init(fileName: String) {
        self.fileName = fileName
    }

    /// Raises the notices of the launch: each warning, then the problem that stops the file from being used,
    /// if any.
    func raiseLaunchNotices(_ startup: ConfigStartup) {
        for warning in startup.warnings {
            raise(.warning(warning))
        }
        if let issue = startup.issue {
            raise(issue)
        }
    }

    /// Raises `issue` once. A problem already raised in this launch does nothing.
    func raise(_ issue: ConfigIssue) {
        let notice = ConfigNotice(issue: issue, fileName: fileName)
        guard log.shouldRaise(notice) else { return }
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                Self.post(notice, to: center)
            case .notDetermined:
                center.requestAuthorization(options: [.alert]) { granted, _ in
                    if granted {
                        Self.post(notice, to: center)
                    }
                }
            default:
                break
            }
        }
    }

    /// Adds the notice to the notification centre. Its key is the identifier, so the same problem replaces
    /// its entry.
    private static func post(_ notice: ConfigNotice, to center: UNUserNotificationCenter) {
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        let request = UNNotificationRequest(identifier: notice.key, content: content, trigger: nil)
        center.add(request)
    }
}
