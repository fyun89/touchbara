import TouchbaraCore

/// Raises the config notices as macOS notifications, through `NotificationPoster`, which also holds the permission
/// rule. Each problem is raised once per launch, through ConfigNoticeLog, so a menu open never repeats it. Main
/// thread only.
final class ConfigNotifier {
    /// The last path component of the config file. A notice names this file name and never a folder path.
    private let fileName: String
    private var log = ConfigNoticeLog()
    private let poster = NotificationPoster()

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
        poster.post(identifier: notice.key, title: notice.title, body: notice.body)
    }
}
