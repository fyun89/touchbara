import Foundation

/// Whether this build can update itself. A release build carries a feed address and a public key in its Info.plist,
/// and a source build carries neither, so a source build shows a caption where the update controls would be.
public enum UpdateAvailability: Equatable {
    /// A build from source: no release feed and no public key, so it never starts the updater and never checks.
    case sourceBuild
    /// A release build: a feed address and a public key, so it starts the updater and can check for updates.
    case release

    /// `.release` only when both the feed address and the public key hold something other than white space.
    public static func of(feedURL: String?, publicKey: String?) -> UpdateAvailability {
        isFilled(feedURL) && isFilled(publicKey) ? .release : .sourceBuild
    }

    /// True when the value holds a character other than white space.
    private static func isFilled(_ value: String?) -> Bool {
        guard let value else { return false }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// The test feed: a feed address that a developer may give a build through a defaults key, to rehearse an update
/// against a pre-release. Only the appcast of one tagged release of this repository, over https, is accepted, so the
/// key cannot point the updater at another server or at another file.
public enum UpdateTestFeed {
    /// The defaults key that holds the test feed address.
    public static let defaultsKey = "updateTestFeed"

    /// The value unchanged when it names this repository's appcast; nil for a missing, blank or any other value.
    public static func accepted(_ value: String?) -> String? {
        guard let value, isOwnAppcast(value) else { return nil }
        return value
    }

    /// True for an https address on github.com with no user, password, port, query or fragment, whose path is the
    /// appcast of one tagged release of this repository.
    private static func isOwnAppcast(_ value: String) -> Bool {
        guard let parts = URLComponents(string: value) else { return false }
        guard parts.scheme?.lowercased() == "https", parts.host?.lowercased() == "github.com" else {
            return false
        }
        guard parts.user == nil, parts.password == nil, parts.port == nil else { return false }
        guard parts.query == nil, parts.fragment == nil else { return false }
        return hasOwnAppcastPath(parts.path)
    }

    /// True for exactly `/<owner>/<name>/releases/download/<tag>/appcast.xml`, with this repository's owner and name.
    /// The tag must be one segment that is not empty and not a dot segment. `URLComponents.path` is already
    /// percent-decoded, so `%2e%2e` shows here as `..`, and an encoded slash adds a segment that the count refuses.
    private static func hasOwnAppcastPath(_ path: String) -> Bool {
        let pieces = path.split(separator: "/", omittingEmptySubsequences: false)
        let segments = pieces.dropFirst().map(String.init)
        guard segments.count == 6, segments[5] == appcastName else { return false }
        let route = [segments[0], segments[1], segments[2], segments[3]]
        guard route == [owner, repository, "releases", "download"] else { return false }
        let tag = segments[4]
        return !tag.isEmpty && tag != "." && tag != ".."
    }

    /// The owner of this repository on GitHub.
    private static let owner = "fyun89"
    /// The name of this repository on GitHub.
    private static let repository = "touchbara"
    /// The file name of the appcast that the feed addresses end in.
    private static let appcastName = "appcast.xml"
}

/// What the app does with the updater at launch: whether the updater starts at all, and whether a check runs at once.
public struct UpdateStartPlan: Equatable {
    /// True when the updater starts. Only a release build starts it.
    public let startsUpdater: Bool
    /// True when a check runs right after the start. Only a release build with the daily check on runs one at once.
    public let checksNow: Bool

    /// The plan for a build of `availability`, given whether the daily check is on.
    public static func of(availability: UpdateAvailability, automaticChecks: Bool) -> UpdateStartPlan {
        switch availability {
        case .sourceBuild:
            return UpdateStartPlan(startsUpdater: false, checksNow: false)
        case .release:
            return UpdateStartPlan(startsUpdater: true, checksNow: automaticChecks)
        }
    }
}

/// What the app knows of the update session that the updater runs: whether it is showing a found update. The status
/// menu offers the update for as long as the session shows it, from the moment it is shown until the session finishes.
public struct UpdateSession {
    /// True from the moment the session shows a found update until the session finishes.
    public private(set) var updateFound = false

    public init() {}

    /// The session shows a found update, so the status menu offers it from now on.
    public mutating func willShow() {
        updateFound = true
    }

    /// The session has finished, so the status menu stops offering the update.
    public mutating func didFinish() {
        updateFound = false
    }
}

/// The words the updater shows. The wording is approved text, so a change to any of them needs that approval first.
public enum UpdateWords {
    /// The title of the check button in Settings and of the menu action that checks for updates.
    public static let checkTitle = "Check for Updates…"
    /// The label of the checkbox that turns the daily check on and off.
    public static let automaticTitle = "Enable Automatic Check"
    /// The caption that a source build shows where the update controls would be.
    public static let sourceBuildCaption = "This copy was built from source and does not update itself."
    /// The title of the status menu row that appears while an update is found.
    public static let menuTitle = "Update Available…"
    /// The spoken label of the disabled check button in a source build: the title, then the caption as written.
    public static var sourceBuildSpokenLabel: String {
        checkTitle + ", " + sourceBuildCaption
    }
}
