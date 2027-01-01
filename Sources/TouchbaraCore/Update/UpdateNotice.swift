/// The update banner: which found update gets one, the words it shows, the identifier and the defaults key it is
/// kept under, and which click opens the update window. Pure: the app's update notifier posts and answers it.
public enum UpdateNotice {
    /// The identifier of the banner. A plain click on a banner with this identifier opens the update window.
    public static let identifier = "update-available"
    /// The user defaults key of the announced versions: every version the user was shown, by a banner or by a check
    /// the user started, so that a relaunch does not repeat a banner.
    public static let defaultsKey = "updateNotifiedVersions"
    /// The action that the notification centre reports for a plain click on a banner. It is the value of the
    /// centre's `UNNotificationDefaultActionIdentifier` constant.
    public static let defaultAction = "com.apple.UNNotificationDefaultActionIdentifier"

    /// True when a found update gets its banner: a check the user did not start, for a version not yet announced.
    /// A check the user started opens its update window at once, so it gets no banner. The match is exact, so "0.3"
    /// does not count as "0.3.0".
    public static func shouldNotify(version: String, notified: [String], userInitiated: Bool) -> Bool {
        !userInitiated && !notified.contains(version)
    }

    /// What one found update does: the banner it posts, if any, and the announced versions to keep after it. Every
    /// sighting counts as announced, from a check the user started or not, so a version seen in a manual check never
    /// gets a banner later. The banner decision uses the versions announced before this sighting.
    public static func sighting(
        of version: String, announced: [String], userInitiated: Bool
    ) -> UpdateSighting {
        UpdateSighting(
            postsBanner: shouldNotify(version: version, notified: announced, userInitiated: userInitiated),
            announced: announced.contains(version) ? announced : announced + [version])
    }

    /// True only for a plain click on the update banner. A dismiss, a custom action or a click on any other notice
    /// opens nothing.
    public static func opensUpdate(identifier: String, action: String) -> Bool {
        identifier == UpdateNotice.identifier && action == defaultAction
    }

    /// True when a notice with `identifier` is shown while the app is frontmost: only the update banner is. A config
    /// notice is not shown then, as it was before the app had a notification delegate.
    public static func presentsWhileActive(identifier: String) -> Bool {
        identifier == UpdateNotice.identifier
    }
}

/// What one found update does: whether its banner is posted, and which versions are announced after it. Pure: the app's
/// update notifier posts the banner and stores the list as this says.
public struct UpdateSighting: Equatable, Sendable {
    /// True when the banner is posted now: a check the user did not start, for a version not announced before.
    public let postsBanner: Bool
    /// The announced versions after this sighting, each listed once.
    public let announced: [String]
}

extension UpdateWords {
    /// The title of the banner for `version`, the version as the update feed gives it.
    public static func noticeTitle(version: String) -> String {
        "Touchbara \(version) is available"
    }

    /// The body of the banner, under its title.
    public static let noticeBody = "Click to see what's new and install it."
}
